unit test.form.design;

{$mode objfpc}{$H+}

{ #564 #562 #565 (+ #568's follow poll): what a TTyForm looks like and writes in the designer.

  #564 -- the LCL Color follows the theme, and a colour the theme gave is not written to the
  form file; one the application or the .lfm set is left alone and is written. Font.Color is
  never touched (plain LCL controls are themed by TTyNativeStyler).
  #562 -- the designer paints the themed background, never over a windowed child (their bounds
  are cut out of the clip first), and TyFormDesignBackground := False takes it back.
  #565 -- the title bar has its run-time height in the designer and the derived height is not
  written; a height given to the bar itself goes back to the form's TitleHeight, which alone pins
  it (TitleHeight := 0 un-pins).
  #709 -- a menu bar dropped on the form lies along its top, is the form's MenuBar and shows its
  TMainMenu; at run time, and for a form that is read, nothing of that happens.

  Every test names the change it is red for. }

interface

uses
  Classes, SysUtils, Types, TypInfo, Graphics, Controls, Forms, StdCtrls, ExtCtrls, LCLType, LCLIntf,
  LMessages, Menus,
  fpcunit, testregistry,
  tyControls.Types, tyControls.Base, tyControls.Controller, tyControls.Form, tyControls.Menu,
  tyControls.Button, tyControls.TyLabel, tyControls.StyleModel, tyControls.FormSurface;

type
  TFormDesignTest = class(TTestCase)
  published
    { #564 }
    procedure TestAThemedColorIsNotWritten;
    procedure TestAGradientGivesTheCentreColour;
    procedure TestAThemedColorIsGivenAndNotWrittenInTheDesigner;
    procedure TestABarThatPublishesColorDoesNotWriteTheThemedOne;
    procedure TestAColorTheApplicationSetIsKeptAndWritten;
    procedure TestAnOldFormFileColorFollowsTheTheme;
    procedure TestAnOwnColorIsKeptAndReadBackIdentically;
    procedure TestTheObjectInspectorDecidesThemedColor;
    procedure TestAColorSetInOnCreateIsKept;
    procedure TestAColorSetDuringAThemeSwitchIsKept;
    procedure TestAnInheritedFormsOwnColorReadsBackConsistently;
    procedure TestAThemeWithoutABackgroundHandsTheColorBack;
    procedure TestTheFormLeavesFontColorAlone;
    procedure TestAPictureBackgroundDoesNotThemeTheColor;
    { #562 }
    procedure TestTheDesignerPaintsTheBackgroundAroundAWindowedChild;
    procedure TestTheDockedDesignerPaintsTheBackgroundAroundAWindowedChild;
    procedure TestTheSwitchTakesTheDesignBackgroundBack;
    procedure TestOnPaintIsNotFiredAndTheGridComesAfter;
    procedure TestAStyleOverrideSetInTheDesignerShowsAtOnce;
    procedure TestAThemedColorKeepsTheChildrensParentBackground;
    procedure TestAFormReadInTheDesignerKeepsTheChildrensParentBackground;
    procedure TestAChildThatShowsItsParentsBackgroundGetsTheThemedOne;
    procedure TestTheDesignerBlitsTheKeptBackground;
    { #565 }
    procedure TestTheBarHasItsRunTimeHeightInTheDesigner;
    procedure TestAPinnedTitleHeightIsWrittenAndReadBack;
    procedure TestSizingTheBarInTheDesignerSnapsBack;
    procedure TestAPaletteDropIsNotAPin;
    procedure TestTitleHeightZeroFollowsTheThemeAgain;
    procedure TestAnOldFormFileHeightIsNotAPin;
    procedure TestOtherBarsWriteTheirHeightAsBefore;
    { #568 }
    procedure TestTheDefaultControllersFollowArmsThePoll;
  end;

  { #709. The bar is made the way the designer makes it (TCustomFormEditor.CreateComponent, then
    TDesigner.AddComponent), or is read from a stream as the designer pastes one. }
  TMenuBarDropTest = class(TTestCase)
  private
    FPasted: TTyMenuBar;
    procedure Pasted(Component: TComponent);
  published
    procedure ABarDroppedOnTheFormLiesAlongItsTop;
    procedure ABarDroppedOnAnOldFormsSurfaceDoesToo;
    procedure ABarDroppedOnAPlainFormDoesToo;
    procedure ABarDroppedElsewhereCanBeSeen;
    procedure ABarWithALongMenuIsAsWideAsItsMenu;
    procedure AWidthDrawnWithTheMouseIsKept;
    procedure TheFormTakesTheBarAsItsMenuBar;
    procedure TheFormKeepsTheMenuBarItHas;
    procedure TheBarTakesTheFormsOnlyMainMenu;
    procedure AmongSeveralMainMenusTheBarTakesNone;
    procedure APastedBarKeepsWhatItWasSavedWith;
    procedure AFormThatIsReadStaysAsItWasSaved;
    procedure ABarMovedToTheFormInTheDesignerStaysAsItIs;
    procedure ABarInsideAnotherControlIsLeftAlone;
    procedure ABarMadeWhileTheFormIsReadIsLeftAlone;
    procedure AtRunTimeNothingHappensByItself;
  end;

implementation

type
  { A descendant bar that publishes Color, as a third party may. }
  TColorBar = class(TTyTitleBar)
  published
    property Color;
  end;

  TDesignForm = class(TTyForm)
  public
    Paints: Integer;
    procedure ForceDesigning(AValue: Boolean = True);
    procedure MarkDesignInstance;
    procedure MarkLoading;
    procedure PaintWindowTo(ADC: HDC);
    function MakeTitleBar(const AName: string = 'Bar1'): TTyTitleBar;
    function FollowArmed: Boolean;
    procedure CountPaint(Sender: TObject);
  end;

  { A designer that answers what TCustomForm asks of it and records PaintGrid: how often, and
    what the form had painted under the grid by then. }
  TGridDesigner = class(TIDesigner)
  public
    Form: TDesignForm;
    Grids: Integer;
    Under: TColor;
    UnderAt: TPoint;
    constructor Create(AForm: TDesignForm);
    function IsDesignMsg(Sender: TControl; var Message: TLMessage): Boolean; override;
    procedure UTF8KeyPress(var UTF8Key: TUTF8Char); override;
    procedure Modified; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure PaintGrid; override;
    procedure ValidateRename(AComponent: TComponent; const CurName, NewName: string); override;
    function GetShiftState: TShiftState; override;
    procedure SelectOnlyThisComponent(AComponent: TComponent); override;
    function UniqueName(const BaseName: string): string; override;
    procedure PrepareFreeDesigner(AFreeComponent: Boolean); override;
  end;

procedure TDesignForm.ForceDesigning(AValue: Boolean);
begin
  SetDesigning(AValue, False);
end;

procedure TDesignForm.MarkDesignInstance;
begin
  SetDesignInstance(True);
end;

procedure TDesignForm.MarkLoading;
begin
  Loading;
end;

procedure TDesignForm.PaintWindowTo(ADC: HDC);
begin
  PaintWindow(ADC);
end;

function TDesignForm.MakeTitleBar(const AName: string): TTyTitleBar;
begin
  Result := TTyTitleBar.Create(Self);   // owned: auto-associates (Notification)
  Result.Name := AName;
  Result.Parent := Self;
  Result.Align := alTop;
end;

function TDesignForm.FollowArmed: Boolean;
begin
  Result := FollowWatchArmed;
end;

procedure TDesignForm.CountPaint(Sender: TObject);
begin
  Inc(Paints);
end;

constructor TGridDesigner.Create(AForm: TDesignForm);
begin
  inherited Create;
  Form := AForm;
  FLookupRoot := AForm;
  Under := clNone;
end;

function TGridDesigner.IsDesignMsg(Sender: TControl; var Message: TLMessage): Boolean;
begin
  Result := False;
end;

procedure TGridDesigner.UTF8KeyPress(var UTF8Key: TUTF8Char); begin end;
procedure TGridDesigner.Modified; begin end;
procedure TGridDesigner.Notification(AComponent: TComponent; Operation: TOperation); begin end;

procedure TGridDesigner.PaintGrid;
begin
  Inc(Grids);
  { the form's Canvas is on the DC being painted while PaintWindow runs }
  Under := Form.Canvas.Pixels[UnderAt.X, UnderAt.Y];
end;

procedure TGridDesigner.ValidateRename(AComponent: TComponent; const CurName, NewName: string); begin end;
function TGridDesigner.GetShiftState: TShiftState; begin Result := []; end;
procedure TGridDesigner.SelectOnlyThisComponent(AComponent: TComponent); begin end;
function TGridDesigner.UniqueName(const BaseName: string): string; begin Result := BaseName + '1'; end;
procedure TGridDesigner.PrepareFreeDesigner(AFreeComponent: Boolean); begin end;

const
  S1 = clFuchsia;   // sentinel: nothing painted here
  S2 = clLime;      // sentinel: the windowed child's own pixels
  cGradient = 'background: linear-gradient(90deg, #ff0000, #0000ff);';

function Hex(R, G, B: Byte): TColor;
begin
  Result := RGBToColor(R, G, B);
end;

function NewForm(AW: Integer = 300; AH: Integer = 200): TDesignForm;
begin
  Result := TDesignForm.CreateNew(nil);
  Result.Name := 'DesignForm1';
  Result.Font.PixelsPerInch := 96;   // the bar heights below are literal 96-PPI values
  Result.SetBounds(0, 0, AW, AH);
end;

{ The component as the IDE writes it: binary, then text. Without the form's LCLVersion line:
  Lazarus 3.0 gives a form that was read from a stream its own version and writes it, later
  versions do not, and no test here is about it. }
function Dump(AComp: TComponent): string;
var
  bin, txt: TMemoryStream;
  lines: TStringList;
  i: Integer;
begin
  bin := TMemoryStream.Create;
  txt := TMemoryStream.Create;
  lines := TStringList.Create;
  try
    bin.WriteComponent(AComp);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    SetString(Result, PChar(txt.Memory), txt.Size);
    if Pos('LCLVersion = ', Result) > 0 then
    begin
      lines.Text := Result;
      for i := lines.Count - 1 downto 0 do
        if Pos('LCLVersion = ', TrimLeft(lines[i])) = 1 then lines.Delete(i);
      Result := lines.Text;
    end;
  finally
    lines.Free;
    txt.Free;
    bin.Free;
  end;
end;

{ The property lines of the object AName in a text dump ('' for the root), without the lines of
  the objects nested in it. }
function Props(const ADump, AName: string): TStringList;
var
  all: TStringList;
  i, depth: Integer;
  t: string;
  inside: Boolean;
begin
  Result := TStringList.Create;
  all := TStringList.Create;
  try
    all.Text := ADump;
    inside := False;
    depth := 0;
    for i := 0 to all.Count - 1 do
    begin
      t := Trim(all[i]);
      if (Copy(t, 1, 7) = 'object ') or (Copy(t, 1, 10) = 'inherited ') then
      begin
        Inc(depth);
        if (not inside) and (((AName = '') and (depth = 1))
           or ((AName <> '') and (Pos(' ' + AName + ':', ' ' + Copy(t, 8, MaxInt)) = 1))) then
        begin
          inside := True;
          depth := 1;
        end;
        Continue;
      end;
      if t = 'end' then
      begin
        Dec(depth);
        if inside and (depth = 0) then Break;
        Continue;
      end;
      if inside and (depth = 1) then Result.Add(t);
    end;
  finally
    all.Free;
  end;
end;

function HasProp(const ADump, AName, AProp: string): Boolean;
var
  l: TStringList;
  i: Integer;
begin
  Result := False;
  l := Props(ADump, AName);
  try
    for i := 0 to l.Count - 1 do
      if Copy(l[i], 1, Length(AProp) + 3) = AProp + ' = ' then Exit(True);
  finally
    l.Free;
  end;
end;

function PropLine(const ADump, AName, AProp: string): string;
var
  l: TStringList;
  i: Integer;
begin
  Result := '';
  l := Props(ADump, AName);
  try
    for i := 0 to l.Count - 1 do
      if Copy(l[i], 1, Length(AProp) + 3) = AProp + ' = ' then Exit(l[i]);
  finally
    l.Free;
  end;
end;

procedure ReadInto(AForm: TComponent; const ALfm: string);
var
  txt, bin: TStringStream;
begin
  RegisterClass(TTyTitleBar);
  RegisterClass(TTyStyleController);
  txt := TStringStream.Create(ALfm);
  bin := TStringStream.Create('');
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(AForm);
  finally
    bin.Free;
    txt.Free;
  end;
end;

function RedSide(C: TColor): Boolean;
begin
  Result := (Red(C) > 150) and (Blue(C) < 110) and (Green(C) < 40);
end;

function BlueSide(C: TColor): Boolean;
begin
  Result := (Blue(C) > 150) and (Red(C) < 110) and (Green(C) < 40);
end;

function ColStr(C: TColor): string;
begin
  C := ColorToRGB(C);
  Result := Format('#%.2x%.2x%.2x', [Red(C), Green(C), Blue(C)]);
end;

{ ===== #564: Color ========================================================= }

procedure TFormDesignTest.TestAThemedColorIsNotWritten;
var
  f: TDesignForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  s: string;
begin
  // Red without the ColorIsStored override: the themed colour is written as the form's own
  // (TCustomForm stores any Color <> clDefault), and comes back as a colour the user set.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #102030; } TyTitleBar { background: #405060; }');
    bar := f.MakeTitleBar;
    f.Controller := ctl;
    AssertEquals('setup: Color themed', Hex($10, $20, $30), f.Color);
    AssertEquals('setup: the bar''s Color themed', Hex($40, $50, $60), bar.Color);
    s := Dump(f);
    AssertFalse('no Color for the form: ' + PropLine(s, '', 'Color'), HasProp(s, '', 'Color'));
    { the bar's Color: TTyTitleBar does not publish it, so a dump of it could never show one --
      TestABarThatPublishesColorDoesNotWriteTheThemedOne checks it on a bar that does }
    AssertFalse('no ParentColor for the bar', HasProp(s, 'Bar1', 'ParentColor'));
    // a theme switch: still the theme's, still not written
    ctl.LoadThemeCss('TyForm { background: #A0B0C0; }');
    AssertEquals('switched: Color follows', Hex($A0, $B0, $C0), f.Color);
    AssertFalse('switched: no Color written', HasProp(Dump(f), '', 'Color'));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestAGradientGivesTheCentreColour;
var
  f: TDesignForm;
  ctl: TTyStyleController;
begin
  // Red when Color follows a SOLID background only (the old ThemeChromeColors): a gradient
  // StyleOverride left the previous, solid theme colour in Color.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #F0F0F0; }');
    f.Controller := ctl;
    AssertEquals('setup', Hex($F0, $F0, $F0), f.Color);
    f.StyleOverride := cGradient;
    { the middle of red -> blue: both channels well up, no green }
    AssertTrue('the centre of the gradient: ' + ColStr(f.Color),
      (Red(f.Color) in [60..200]) and (Blue(f.Color) in [60..200]) and (Green(f.Color) < 40));
    AssertFalse('not written', HasProp(Dump(f), '', 'Color'));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestAThemedColorIsGivenAndNotWrittenInTheDesigner;
var
  f: TDesignForm;
  ctl: TTyStyleController;
  pnl: TPanel;
  s: string;
begin
  // Red when the designer's form keeps its LCL Color (a plain TPanel with ParentColor previews
  // grey on a dark form) or when the colour it is given there is written to the .lfm.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    f.ForceDesigning;
    ctl.LoadThemeCss('TyForm { background: #203040; }');
    pnl := TPanel.Create(f);
    pnl.Name := 'Panel1';
    pnl.Parent := f;
    f.Controller := ctl;
    AssertEquals('Color themed in the designer', Hex($20, $30, $40), f.Color);
    AssertEquals('a ParentColor TPanel shows it', Hex($20, $30, $40), pnl.Color);
    s := Dump(f);
    AssertFalse('no Color for the form: ' + PropLine(s, '', 'Color'), HasProp(s, '', 'Color'));
    AssertFalse('nor for the panel', HasProp(s, 'Panel1', 'Color'));
    f.StyleOverride := cGradient;
    AssertTrue('a gradient: its centre: ' + ColStr(f.Color),
      (Red(f.Color) in [60..200]) and (Blue(f.Color) in [60..200]));
    AssertFalse('still not written', HasProp(Dump(f), '', 'Color'));
    // the Object Inspector: a colour, then clDefault again -- the theme's at once
    f.Color := clRed;
    AssertEquals('written', 'Color = clRed', PropLine(Dump(f), '', 'Color'));
    f.Color := clDefault;
    AssertTrue('clDefault in the designer: the theme''s again: ' + ColStr(f.Color),
      (Red(f.Color) in [60..200]) and (Blue(f.Color) in [60..200]));
    AssertFalse('... and not written', HasProp(Dump(f), '', 'Color'));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestABarThatPublishesColorDoesNotWriteTheThemedOne;
var
  f: TDesignForm;
  bar: TColorBar;
  ctl: TTyStyleController;
  s: string;
begin
  // Red without TTyCustomTitleBar.ColorIsStored: in the designer (where the bar's own
  // KeepColorThemed never runs) the colour the form's theme gives the bar is written by a bar
  // that publishes Color.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    f.ForceDesigning;
    ctl.LoadThemeCss('TyForm { background: #102030; } TyTitleBar { background: #405060; }');
    bar := TColorBar.Create(f);
    bar.Name := 'Bar1';
    bar.Parent := f;
    AssertTrue('setup: the primary bar', f.TitleBar = bar);
    f.Controller := ctl;
    AssertEquals('the bar themed in the designer', Hex($40, $50, $60), bar.Color);
    s := Dump(f);
    AssertFalse('no Color for the bar: ' + PropLine(s, 'Bar1', 'Color'), HasProp(s, 'Bar1', 'Color'));
    // one set on the bar is its own, and is written
    bar.Color := clRed;
    f.ApplyChromeTheme(ctl);
    AssertEquals('kept', clRed, bar.Color);
    AssertEquals('written', 'Color = clRed', PropLine(Dump(f), 'Bar1', 'Color'));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestAColorTheApplicationSetIsKeptAndWritten;
var
  f: TDesignForm;
  ctl: TTyStyleController;
  s: string;
begin
  // Review focus 5. Red when the theme overwrites a colour that is not its own (the old rule
  // for a form with a Controller: always), or when such a colour is not written.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #102030; }');
    f.Controller := ctl;
    f.Color := clRed;
    ctl.LoadThemeCss('TyForm { background: #405060; }');
    AssertEquals('kept over a theme switch', clRed, f.Color);
    f.ApplyChromeTheme(ctl);
    AssertEquals('kept over ApplyChromeTheme', clRed, f.Color);
    f.StyleOverride := 'background: #0A0B0C;';
    AssertEquals('kept over a StyleOverride', clRed, f.Color);
    s := Dump(f);
    AssertEquals('written', 'Color = clRed', PropLine(s, '', 'Color'));
    // set back to clDefault: the theme's again, at once (red when it waits for the theme key to
    // move: nothing else here moves it)
    f.Color := clDefault;
    AssertEquals('handed back with clDefault', Hex($0A, $0B, $0C), f.Color);
    AssertFalse('... and not written', HasProp(Dump(f), '', 'Color'));
  finally
    f.Free;
    ctl.Free;
  end;
end;

const
  { as a 3.0 / 3.99 designer wrote a form whose Controller was set in the Object Inspector: the
    design-time theme's background in Color, no ThemedColor }
  cOldColorLfm =
    'object DesignForm1: TDesignForm' + LineEnding +
    '  Left = 0' + LineEnding +
    '  Top = 0' + LineEnding +
    '  Width = 300' + LineEnding +
    '  Height = 200' + LineEnding +
    '  Color = clRed' + LineEnding +
    '  Controller = Ctl1' + LineEnding +
    '  object Ctl1: TTyStyleController' + LineEnding +
    '  end' + LineEnding +
    'end' + LineEnding;
  { written by this version for a colour the application chose }
  cOwnColorLfm =
    'object DesignForm1: TDesignForm' + LineEnding +
    '  Left = 0' + LineEnding +
    '  Top = 0' + LineEnding +
    '  Width = 300' + LineEnding +
    '  Height = 200' + LineEnding +
    '  Color = clRed' + LineEnding +
    '  ThemedColor = False' + LineEnding +
    '  Controller = Ctl1' + LineEnding +
    '  object Ctl1: TTyStyleController' + LineEnding +
    '  end' + LineEnding +
    'end' + LineEnding;

type
  { Sets Color where an application's OnCreate would. }
  TOnCreateColorForm = class(TDesignForm)
  protected
    procedure DoCreate; override;
  end;

procedure TOnCreateColorForm.DoCreate;
begin
  inherited DoCreate;
  Color := clRed;
end;

procedure TFormDesignTest.TestAnOldFormFileColorFollowsTheTheme;
var
  f: TDesignForm;
  designing: Boolean;
  s: string;
begin
  // Red while a Color read from the form file counts as the application's: every form whose
  // Controller was set in an older designer carries the design-time theme's colour there, and
  // kept it through every theme switch after the upgrade (3.0 overwrote it at each apply).
  for designing := False to True do
  begin
    f := TDesignForm.CreateNew(nil);
    try
      if designing then f.ForceDesigning;
      ReadInto(f, cOldColorLfm);
      AssertNotNull('setup: the controller streamed', f.Controller);
      { a form read from text without a ThemedColor line has the declared default -- the
        streamed equivalent of Create with a form resource }
      AssertEquals('ThemedColor: the declared default, designing=' + BoolToStr(designing, True),
        GetPropInfo(f, 'ThemedColor')^.Default, Ord(f.ThemedColor));
      AssertTrue('ThemedColor, designing=' + BoolToStr(designing, True), f.ThemedColor);
      AssertEquals('setup: the controller''s theme is solid', Ord(tfkSolid),
        Ord(f.CurrentStyle.Background.Kind));
      AssertEquals('the streamed colour replaced by the theme''s, designing=' + BoolToStr(designing, True),
        ColStr(TyColorToLCL(f.CurrentStyle.Background.Color)), ColStr(f.Color));
      AssertFalse('... not the streamed one', f.Color = clRed);
      TTyStyleController(f.Controller).LoadThemeCss('TyForm { background: #405060; }');
      AssertEquals('follows a switch, designing=' + BoolToStr(designing, True),
        ColStr(Hex($40, $50, $60)), ColStr(f.Color));
      s := Dump(f);
      AssertFalse('no Color written: ' + PropLine(s, '', 'Color'), HasProp(s, '', 'Color'));
      AssertFalse('no ThemedColor written', HasProp(s, '', 'ThemedColor'));
    finally
      f.Free;
    end;
  end;
end;

procedure TFormDesignTest.TestAnOwnColorIsKeptAndReadBackIdentically;
var
  f, g: TDesignForm;
  s: string;
begin
  // Red when a colour marked as the application's (ThemedColor = False) is themed at Loaded or
  // by a switch, or when what this version writes does not read back to the same text.
  f := TDesignForm.CreateNew(nil);
  g := nil;
  try
    ReadInto(f, cOwnColorLfm);
    AssertFalse('ThemedColor read', f.ThemedColor);
    AssertEquals('kept', clRed, f.Color);
    TTyStyleController(f.Controller).LoadThemeCss('TyForm { background: #405060; }');
    AssertEquals('kept over a switch', clRed, f.Color);
    s := Dump(f);
    AssertEquals('Color written', 'Color = clRed', PropLine(s, '', 'Color'));
    AssertEquals('ThemedColor written', 'ThemedColor = False', PropLine(s, '', 'ThemedColor'));
    FreeAndNil(f);   // its name is taken while it lives (the reader would rename the copy)
    g := TDesignForm.CreateNew(nil);
    ReadInto(g, s);
    AssertEquals('read back to the same text', s, Dump(g));
  finally
    g.Free;
    f.Free;
  end;
end;

procedure TFormDesignTest.TestTheObjectInspectorDecidesThemedColor;
var
  f, g: TDesignForm;
  ctl: TTyStyleController;
  s: string;
begin
  // Red when a Color typed in the Object Inspector does not make the colour the application's
  // (it would be replaced at the next load), when a colour equal to the theme's is still taken
  // for the theme's, or when ThemedColor := True / Color := clDefault do not give the theme's
  // colour back at once with nothing written.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  g := nil;
  try
    f.ForceDesigning;
    ctl.LoadThemeCss('TyForm { background: #102030; }');
    f.Controller := ctl;
    AssertTrue('setup: themed', f.ThemedColor);
    AssertEquals('setup: the theme''s', ColStr(Hex($10, $20, $30)), ColStr(f.Color));
    AssertTrue('declared default = constructor value',
      GetPropInfo(f, 'ThemedColor')^.Default = Ord(True));
    s := Dump(f);
    AssertFalse('a form that touched neither: no Color', HasProp(s, '', 'Color'));
    AssertFalse('... no ThemedColor', HasProp(s, '', 'ThemedColor'));
    f.Color := clRed;
    AssertFalse('Color set: the application''s', f.ThemedColor);
    s := Dump(f);
    AssertEquals('Color written', 'Color = clRed', PropLine(s, '', 'Color'));
    AssertEquals('ThemedColor written', 'ThemedColor = False', PropLine(s, '', 'ThemedColor'));
    f.ThemedColor := True;
    AssertEquals('ThemedColor := True: the theme''s at once', ColStr(Hex($10, $20, $30)), ColStr(f.Color));
    s := Dump(f);
    AssertFalse('neither written: Color', HasProp(s, '', 'Color'));
    AssertFalse('neither written: ThemedColor', HasProp(s, '', 'ThemedColor'));
    f.Color := Hex($10, $20, $30);   // exactly the theme's value, set on purpose
    AssertFalse('a colour equal to the theme''s is still the application''s', f.ThemedColor);
    ctl.LoadThemeCss('TyForm { background: #405060; }');
    AssertEquals('kept over a switch', ColStr(Hex($10, $20, $30)), ColStr(f.Color));
    f.Color := clDefault;
    AssertTrue('clDefault: the theme''s again', f.ThemedColor);
    AssertEquals('... at once', ColStr(Hex($40, $50, $60)), ColStr(f.Color));
    f.ThemedColor := False;
    AssertEquals('ThemedColor := False keeps the colour', ColStr(Hex($40, $50, $60)), ColStr(f.Color));
    ctl.LoadThemeCss('TyForm { background: #708090; }');
    AssertEquals('... as the application''s', ColStr(Hex($40, $50, $60)), ColStr(f.Color));
    // a themed form written by this version reads back to the same text
    f.ThemedColor := True;
    s := Dump(f);
    FreeAndNil(f);   // its name is taken while it lives (the reader would rename the copy)
    g := TDesignForm.CreateNew(nil);
    ReadInto(g, s);
    AssertEquals('read back to the same text', s, Dump(g));
  finally
    g.Free;
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestAColorSetInOnCreateIsKept;
var
  f: TDesignForm;
  ctl: TTyStyleController;
begin
  // Red when a colour the application sets in OnCreate is taken for the theme's (replaced by the
  // next theme change).
  ctl := TTyStyleController.Create(nil);
  f := TOnCreateColorForm.CreateNew(nil);
  try
    AssertEquals('setup: set in OnCreate', clRed, f.Color);
    AssertFalse('the application''s', f.ThemedColor);
    ctl.LoadThemeCss('TyForm { background: #102030; }');
    f.Controller := ctl;
    AssertEquals('kept', clRed, f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

{ ===== #564: Font.Color ==================================================== }

procedure TFormDesignTest.TestTheFormLeavesFontColorAlone;
var
  f: TDesignForm;
  ctl: TTyStyleController;
  ed: TEdit;
  designing: Boolean;
  c0, e0: TColor;
begin
  // Red when the form writes the theme's ink into Font.Color: a native TEdit with ParentFont
  // takes it while its background stays the system's clWindow -- light text on white on a dark
  // theme. Plain LCL controls are themed by TTyNativeStyler, font and background together.
  for designing := False to True do
  begin
    ctl := TTyStyleController.Create(nil);
    f := NewForm;
    try
      if designing then f.ForceDesigning;
      ed := TEdit.Create(f);
      ed.Parent := f;
      c0 := f.Font.Color;
      e0 := ed.Font.Color;
      AssertEquals('precondition: the default', Integer(clDefault), Integer(c0));
      ctl.LoadThemeCss('TyForm { background: #000000; } TyLabel { color: #F0F0F0; }');
      f.Controller := ctl;
      AssertEquals('a dark theme: Font.Color unchanged, designing=' + BoolToStr(designing, True),
        Integer(c0), Integer(f.Font.Color));
      ctl.LoadThemeCss('TyForm { background: #000000; color: #123456; }');
      AssertEquals('TyForm { color }: Font.Color unchanged, designing=' + BoolToStr(designing, True),
        Integer(c0), Integer(f.Font.Color));
      AssertEquals('the ParentFont TEdit unchanged', Integer(e0), Integer(ed.Font.Color));
      AssertTrue('the TEdit still follows the form''s font', ed.ParentFont);
      AssertFalse('nothing written', Pos('Font.Color', Dump(f)) > 0);
    finally
      f.Free;
      ctl.Free;
    end;
  end;
end;

{ ===== #562: the design surface ============================================ }

{ Paint the form under design through its real PaintWindow into a bitmap filled with S1, the
  button's rectangle pre-filled with S2. Asserts the button keeps S2 on every sampled pixel and
  answers two pixels away from the children: ALeft near the top, ARight near the bottom.
  PaintWindow straight onto the bitmap's DC: the form's own paint as the widgetset delivers it
  after its own double buffer (Win32 forces one in the designer, SendPaintMessage) or without
  one -- either way the form gets a DC to paint on, so DoubleBuffered changes nothing here and
  is not varied. The parent-background path (WM_PRINTCLIENT) has its own test. }
procedure PaintDesigned(AForm: TDesignForm; ABtn: TControl;
  out ALeft, ARight, AInLabel: TColor; out AButtonOk: Boolean; out ABad: string);
var
  bmp: Graphics.TBitmap;
  x, y, i: Integer;
  r: TRect;
begin
  bmp := Graphics.TBitmap.Create;
  try
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(AForm.ClientWidth, AForm.ClientHeight);
    bmp.Canvas.Brush.Style := bsSolid;
    bmp.Canvas.Brush.Color := S1;
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    r := ABtn.BoundsRect;
    bmp.Canvas.Brush.Color := S2;
    bmp.Canvas.FillRect(r);
    AForm.PaintWindowTo(bmp.Canvas.Handle);
    AButtonOk := True;
    ABad := '';
    y := r.Top;
    while y < r.Bottom do
    begin
      x := r.Left;
      while x < r.Right do
      begin
        if bmp.Canvas.Pixels[x, y] <> S2 then
        begin
          AButtonOk := False;
          ABad := Format('(%d,%d)=%s', [x, y, ColStr(bmp.Canvas.Pixels[x, y])]);
        end;
        Inc(x, 4);
      end;
      Inc(y, 4);
    end;
    // the corners exactly
    for i := 0 to 3 do
    begin
      if Odd(i) then x := r.Right - 1 else x := r.Left;
      if i >= 2 then y := r.Bottom - 1 else y := r.Top;
      if bmp.Canvas.Pixels[x, y] <> S2 then
      begin
        AButtonOk := False;
        ABad := Format('corner (%d,%d)=%s', [x, y, ColStr(bmp.Canvas.Pixels[x, y])]);
      end;
    end;
    { 90deg is this painter's vertical axis (a plain math angle, see test.formgradientbg):
      red at the top, blue at the bottom }
    ALeft := bmp.Canvas.Pixels[bmp.Width - 50, 15];
    ARight := bmp.Canvas.Pixels[bmp.Width - 50, bmp.Height - 15];
    AInLabel := bmp.Canvas.Pixels[15, 15];
  finally
    bmp.Free;
  end;
end;

procedure DesignPaintCase(ATest: TFormDesignTest; ADocked: Boolean);
var
  f: TDesignForm;
  btn: TButton;
  lbl: TLabel;
  left, right, inLbl: TColor;
  ok: Boolean;
  bad, tag: string;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    if ADocked then
    begin
      { Lazarus's docked designer: csDesignInstance kept, the root's csDesigning cleared }
      f.MarkDesignInstance;
      f.ForceDesigning(False);
    end;
    f.StyleOverride := cGradient;
    btn := TButton.Create(f);
    btn.Parent := f;
    btn.SetBounds(110, 70, 80, 40);
    lbl := TLabel.Create(f);
    lbl.Parent := f;
    lbl.AutoSize := False;
    lbl.SetBounds(10, 10, 40, 16);
    lbl.Caption := '';
    tag := Format(' (docked=%s)', [BoolToStr(ADocked, True)]);
    PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    // red with the clip exclusion gone: the fill lands on the button's pixels
    ATest.AssertTrue('the windowed child keeps every pixel ' + bad + tag, ok);
    // red with the early exit restored: S1 stays
    ATest.AssertTrue('above the children: the gradient''s red, ' + ColStr(left) + tag, RedSide(left));
    ATest.AssertTrue('below them: its blue, ' + ColStr(right) + tag, BlueSide(right));
    // a graphic child is not cut out: LCL paints it over the background, as at run time
    ATest.AssertTrue('under the graphic child: painted, ' + ColStr(inLbl) + tag, inLbl <> S1);
  finally
    f.Free;
  end;
end;

procedure TFormDesignTest.TestAThemeWithoutABackgroundHandsTheColorBack;
var
  f: TDesignForm;
  ctl: TTyStyleController;
  btn: TButton;
  left, right, inLbl: TColor;
  ok: Boolean;
  bad: string;
begin
  // Red when a switch to a theme that gives the form no background leaves the previous theme's
  // colour in Color while it still counts as themed: RenderBackgroundTo paints that stale colour,
  // and it is never the application's to keep.
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    btn := TButton.Create(f);
    btn.Parent := f;
    btn.SetBounds(110, 70, 80, 40);
    ctl.LoadThemeCss('TyForm { background: #102030; }');
    f.Controller := ctl;
    AssertEquals('setup: themed', Hex($10, $20, $30), f.Color);
    { a theme that dresses TyForm without a background (it takes the key over from the base
      layer: no background at all) }
    ctl.LoadThemeCss('TyForm { color: #000000; }');
    AssertFalse('setup: the theme gives the form no background',
      tpBackground in f.CurrentStyle.Present);
    AssertTrue('handed back: ' + ColStr(f.Color), f.Color = clDefault);
    AssertFalse('not written', HasProp(Dump(f), '', 'Color'));
    PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    AssertFalse('the old theme''s colour is not painted: ' + ColStr(right),
      ColStr(right) = ColStr(Hex($10, $20, $30)));
    // and a theme with one again: themed again
    ctl.LoadThemeCss('TyForm { background: #405060; }');
    AssertEquals('themed again', Hex($40, $50, $60), f.Color);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestTheDesignerPaintsTheBackgroundAroundAWindowedChild;
begin
  DesignPaintCase(Self, False);
end;

procedure TFormDesignTest.TestTheDockedDesignerPaintsTheBackgroundAroundAWindowedChild;
begin
  DesignPaintCase(Self, True);
end;

procedure TFormDesignTest.TestTheSwitchTakesTheDesignBackgroundBack;
var
  f: TDesignForm;
  btn: TButton;
  left, right, inLbl: TColor;
  ok: Boolean;
  bad: string;
begin
  // Red when TyFormDesignBackground has no effect (an option without effect is a bug).
  f := NewForm;
  try
    f.ForceDesigning;
    f.StyleOverride := cGradient;
    btn := TButton.Create(f);
    btn.Parent := f;
    btn.SetBounds(110, 70, 80, 40);
    TyFormDesignBackground := False;
    try
      PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    finally
      TyFormDesignBackground := True;
    end;
    AssertTrue('the button untouched ' + bad, ok);
    AssertEquals('nothing themed painted (left)', ColStr(S1), ColStr(left));
    AssertEquals('nothing themed painted (right)', ColStr(S1), ColStr(right));
    // and on again
    PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    AssertTrue('on again: painted', RedSide(left));
  finally
    f.Free;
  end;
end;

procedure TFormDesignTest.TestOnPaintIsNotFiredAndTheGridComesAfter;
var
  f: TDesignForm;
  d: TGridDesigner;
  bmp: Graphics.TBitmap;
begin
  // Red when OnPaint fires on the design surface, or when the grid is painted before the
  // background (then the background would cover it).
  f := NewForm;
  d := nil;
  try
    f.ForceDesigning;
    f.StyleOverride := cGradient;
    f.OnPaint := @f.CountPaint;
    d := TGridDesigner.Create(f);
    d.UnderAt := Point(f.ClientWidth - 50, 15);   // the gradient's red end (top)
    f.Designer := d;
    bmp := Graphics.TBitmap.Create;
    try
      bmp.PixelFormat := pf24bit;
      bmp.SetSize(f.ClientWidth, f.ClientHeight);
      bmp.Canvas.Brush.Color := S1;
      bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
      f.PaintWindowTo(bmp.Canvas.Handle);
    finally
      bmp.Free;
    end;
    AssertEquals('OnPaint not fired in the designer', 0, f.Paints);
    AssertEquals('PaintGrid called once', 1, d.Grids);
    AssertTrue('the background was there when the grid was drawn: ' + ColStr(d.Under), RedSide(d.Under));
  finally
    f.Designer := nil;
    f.Free;
    d.Free;
  end;
end;

procedure TFormDesignTest.TestAStyleOverrideSetInTheDesignerShowsAtOnce;
var
  f: TDesignForm;
  btn: TTyButton;
  plain: TButton;
  fill: TTyFill;
  left, right, inLbl: TColor;
  ok: Boolean;
  bad: string;
begin
  // Red when the designer's form paints what it painted before the StyleOverride, or when the
  // controls on it take a different background from the one it paints.
  f := NewForm;
  try
    f.ForceDesigning;
    plain := TButton.Create(f);
    plain.Parent := f;
    plain.SetBounds(110, 70, 80, 40);
    btn := TTyButton.Create(f);
    btn.Parent := f;
    btn.SetBounds(0, 0, 60, 24);
    f.StyleOverride := 'background: #102030;';
    PaintDesigned(f, plain, left, right, inLbl, ok, bad);
    AssertEquals('painted: the override', ColStr(Hex($10, $20, $30)), ColStr(right));
    AssertTrue('resolved', TyResolveParentBgFill(btn, Rect(0, 0, btn.Width, btn.Height), fill, True));
    AssertEquals('the child agrees', ColStr(Hex($10, $20, $30)), ColStr(TyColorToLCL(fill.Color)));
    f.StyleOverride := 'background: #405060;';
    PaintDesigned(f, plain, left, right, inLbl, ok, bad);
    AssertEquals('changed: painted', ColStr(Hex($40, $50, $60)), ColStr(right));
    AssertTrue('resolved again', TyResolveParentBgFill(btn, Rect(0, 0, btn.Width, btn.Height), fill, True));
    AssertEquals('changed: the child agrees', ColStr(Hex($40, $50, $60)), ColStr(TyColorToLCL(fill.Color)));
  finally
    f.Free;
  end;
end;

procedure TFormDesignTest.TestAThemedColorKeepsTheChildrensParentBackground;
var
  f: TDesignForm;
  before, after, inner: TGroupBox;
  pnl, outer: TPanel;
  s: string;
begin
  // Red without TyParentBgControls / the InsertControl check: TControl.SetColor turns
  // ParentBackground off whenever a ParentColor child copies its parent's colour, so every
  // TGroupBox / TPanel on a themed form became opaque and showed the flat themed colour instead
  // of the form's background -- and the designer wrote 'ParentBackground = False' for it.
  f := NewForm;
  try
    f.ForceDesigning;
    f.StyleOverride := 'background: #102030;';
    AssertEquals('setup: the theme gave the form a colour', ColStr(Hex($10, $20, $30)), ColStr(f.Color));
    before := TGroupBox.Create(f);
    before.Name := 'GroupBox1';
    AssertTrue('setup: a new box shows its parent''s background', before.ParentBackground);
    before.Parent := f;             // copies the form's themed colour (InsertControl)
    pnl := TPanel.Create(f);
    pnl.Name := 'Panel1';
    pnl.ParentBackground := True;   // a TPanel shows its parent's background on request
    pnl.Parent := f;
    AssertTrue('put on a themed form: the box keeps ParentBackground', before.ParentBackground);
    AssertTrue('... and the panel', pnl.ParentBackground);
    { a box in a ParentColor panel: the colour goes on down to it }
    outer := TPanel.Create(f);
    inner := TGroupBox.Create(f);
    inner.Parent := outer;
    outer.Parent := f;
    AssertEquals('setup: the colour went down', ColStr(f.Color), ColStr(inner.Color));
    AssertTrue('a box in a panel put on a themed form keeps it', inner.ParentBackground);
    f.StyleOverride := cGradient;   // the theme gives the form another colour: they copy it
    AssertTrue('setup: the new colour copied', before.Color = f.Color);
    after := TGroupBox.Create(f);
    after.Name := 'GroupBox2';
    after.Parent := f;              // put on a form whose colour is the theme's: copies it
    AssertEquals('setup: copied on insert', ColStr(f.Color), ColStr(after.Color));
    AssertTrue('a theme change: the box keeps ParentBackground', before.ParentBackground);
    AssertTrue('... and the panel', pnl.ParentBackground);
    AssertTrue('a box put on afterwards keeps it', after.ParentBackground);
    AssertTrue('a theme change: the box in the panel keeps it', inner.ParentBackground);
    AssertFalse('the box is not opaque (LCL would cut it out of the form''s paint)',
      csOpaque in before.ControlStyle);
    s := Dump(f);
    AssertFalse('nothing written for GroupBox1', HasProp(s, 'GroupBox1', 'ParentBackground'));
    AssertFalse('nothing written for GroupBox2', HasProp(s, 'GroupBox2', 'ParentBackground'));
    AssertFalse('Panel1: not written as False', PropLine(s, 'Panel1', 'ParentBackground') = 'ParentBackground = False');
  finally
    f.Free;
  end;
end;

const
  cParentBgLfm =
    'object DesignForm1: TDesignForm' + LineEnding +
    '  Left = 0' + LineEnding +
    '  Top = 0' + LineEnding +
    '  Width = 300' + LineEnding +
    '  Height = 200' + LineEnding +
    '  StyleOverride = ''background: linear-gradient(90deg, #ff0000, #0000ff);''' + LineEnding +
    '  object GroupBox1: TGroupBox' + LineEnding +
    '    Left = 10' + LineEnding +
    '    Top = 10' + LineEnding +
    '    Width = 100' + LineEnding +
    '    Height = 100' + LineEnding +
    '  end' + LineEnding +
    '  object Panel2: TPanel' + LineEnding +
    '    Left = 150' + LineEnding +
    '    Top = 10' + LineEnding +
    '    Width = 100' + LineEnding +
    '    Height = 100' + LineEnding +
    '    ParentBackground = True' + LineEnding +
    '  end' + LineEnding +
    '  object Panel3: TPanel' + LineEnding +
    '    Left = 10' + LineEnding +
    '    Top = 120' + LineEnding +
    '    Width = 200' + LineEnding +
    '    Height = 70' + LineEnding +
    '    object GroupBox3: TGroupBox' + LineEnding +
    '      Left = 5' + LineEnding +
    '      Top = 5' + LineEnding +
    '      Width = 100' + LineEnding +
    '      Height = 50' + LineEnding +
    '    end' + LineEnding +
    '  end' + LineEnding +
    'end' + LineEnding;

procedure TFormDesignTest.TestAFormReadInTheDesignerKeepsTheChildrensParentBackground;
var
  f: TDesignForm;
  gb, pnl, nested: TControl;
  designing: Boolean;
begin
  // Red when a form read from its .lfm (as the designer opens it, or at run time) leaves a
  // TGroupBox / a TPanel with ParentBackground opaque: the themed colour copied into them on the
  // way turned ParentBackground off (TControl.SetColor).
  RegisterClass(TGroupBox);
  RegisterClass(TPanel);
  for designing := False to True do
  begin
    f := TDesignForm.CreateNew(nil);
    try
      if designing then f.ForceDesigning;
      ReadInto(f, cParentBgLfm);
      gb := f.FindComponent('GroupBox1') as TControl;
      pnl := f.FindComponent('Panel2') as TControl;
      nested := f.FindComponent('GroupBox3') as TControl;
      AssertTrue('setup: themed ' + ColStr(f.Color), f.Color <> clDefault);
      AssertTrue('the box keeps ParentBackground, designing=' + BoolToStr(designing, True),
        csParentBackground in gb.ControlStyle);
      AssertTrue('the panel keeps it, designing=' + BoolToStr(designing, True),
        csParentBackground in pnl.ControlStyle);
      AssertTrue('a box in a ParentColor panel keeps it, designing=' + BoolToStr(designing, True),
        csParentBackground in nested.ControlStyle);
      AssertEquals('... and has the form''s colour (ParentColor)', ColStr(f.Color), ColStr(nested.Color));
      AssertFalse('nothing written for GroupBox1', HasProp(Dump(f), 'GroupBox1', 'ParentBackground'));
      f.HandleNeeded;
      AssertTrue('... with a window too, designing=' + BoolToStr(designing, True),
        (csParentBackground in gb.ControlStyle) and (csParentBackground in pnl.ControlStyle)
        and (csParentBackground in nested.ControlStyle));
    finally
      f.Free;
    end;
  end;
end;

procedure TFormDesignTest.TestAChildThatShowsItsParentsBackgroundGetsTheThemedOne;
{$IFDEF LCLWin32}
const
  WM_PRINTCLIENT = $0318;
  PRF_CLIENT = $0004;
var
  f: TDesignForm;
  gb: TGroupBox;
  bmp: Graphics.TBitmap;
  dc: HDC;
  top, bottom: TColor;
{$ENDIF}
begin
  {$IFDEF LCLWin32}
  // Red when the form cuts the requesting child out of the paint it asked for: a TGroupBox (a
  // TPanel with ParentBackground, a themed check box) has its parent paint into the child's own
  // DC (DrawThemeParentBackground -> WM_PRINTCLIENT), shifted to the child's position -- the
  // clip exclusion of the form's own paint then removes every pixel of it, and the designer
  // shows the plain LCL Color behind the box where run time shows the gradient.
  f := NewForm;
  bmp := Graphics.TBitmap.Create;
  try
    f.ForceDesigning;
    f.StyleOverride := cGradient;
    gb := TGroupBox.Create(f);
    gb.Parent := f;
    gb.SetBounds(110, 10, 80, 180);
    AssertTrue('setup: it shows its parent''s background', gb.ParentBackground
      and not (csOpaque in gb.ControlStyle));
    f.HandleNeeded;
    bmp.PixelFormat := pf24bit;
    bmp.SetSize(gb.Width, gb.Height);
    bmp.Canvas.Brush.Style := bsSolid;
    bmp.Canvas.Brush.Color := S1;
    bmp.Canvas.FillRect(0, 0, bmp.Width, bmp.Height);
    dc := bmp.Canvas.Handle;
    { what DrawParentBackground does: the child's DC, its origin moved to the child's place in
      the parent, then the parent asked to paint its client into it }
    SetViewPortOrgEx(dc, -gb.Left, -gb.Top, nil);
    SendMessage(f.Handle, WM_PRINTCLIENT, WParam(dc), PRF_CLIENT);
    SetViewPortOrgEx(dc, 0, 0, nil);
    { 90deg: red at the top of the form, blue at its bottom (see PaintDesigned) }
    top := bmp.Canvas.Pixels[bmp.Width div 2, 5];
    bottom := bmp.Canvas.Pixels[bmp.Width div 2, bmp.Height - 5];
    AssertTrue('the box''s top: the gradient''s red, ' + ColStr(top), RedSide(top));
    AssertTrue('the box''s bottom: its blue, ' + ColStr(bottom), BlueSide(bottom));
  finally
    bmp.Free;
    f.Free;
  end;
  {$ELSE}
  Ignore('the parent-background request (WM_PRINTCLIENT) is a Win32 path');
  {$ENDIF}
end;

procedure TFormDesignTest.TestTheDesignerBlitsTheKeptBackground;
var
  f: TDesignForm;
  btn: TButton;
  left, right, inLbl: TColor;
  ok: Boolean;
  bad: string;
  n0: Integer;
begin
  // Red when the design-time paint renders the whole client into a fresh bitmap on every paint
  // (the designer repaints the form at each step of a control dragged over it): nothing is kept,
  // BackgroundRenders never moves. And red when the kept copy outlives a StyleOverride set in the
  // Object Inspector: the old colour is painted.
  f := NewForm;
  try
    f.ForceDesigning;
    btn := TButton.Create(f);
    btn.Parent := f;
    btn.SetBounds(110, 70, 80, 40);
    { with a frame: a plain colour alone is filled and keeps no picture (#807) }
    f.StyleOverride := 'background: #102030; border-color: #203040; border-width: 1;';
    n0 := f.BackgroundRenders;
    PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    AssertEquals('two paints, nothing changed: rendered once, then the kept copy', 1,
      f.BackgroundRenders - n0);
    AssertEquals('the kept copy painted', ColStr(Hex($10, $20, $30)), ColStr(right));
    AssertTrue('the button still cut out ' + bad, ok);
    f.StyleOverride := 'background: #405060; border-color: #203040; border-width: 1;';
    n0 := f.BackgroundRenders;
    PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    AssertEquals('a StyleOverride: rendered again', 1, f.BackgroundRenders - n0);
    AssertEquals('... and the new look painted', ColStr(Hex($40, $50, $60)), ColStr(right));
    f.StyleOverride := 'background: #506070; border-width: 0;';
    n0 := f.BackgroundRenders;
    PaintDesigned(f, btn, left, right, inLbl, ok, bad);
    AssertEquals('a plain colour: no picture', 0, f.BackgroundRenders - n0);
    AssertEquals('... which is there', ColStr(Hex($50, $60, $70)), ColStr(right));
    AssertTrue('... and the button is cut out of it ' + bad, ok);
  finally
    f.Free;
  end;
end;

procedure TFormDesignTest.TestAPictureBackgroundDoesNotThemeTheColor;
const
  cPic = 'background-image: url(none.png);';
var
  f: TDesignForm;
  ctl: TTyStyleController;
  btn: TTyButton;
  fill: TTyFill;
  designing, viaOverride, withColor: Boolean;
  css, tag: string;
begin
  // Red when a picture background gives the form a Color: TyFillCentreColor answers the fill's
  // Color for anything but a gradient, which the parser leaves 0 for a picture -- the form turned
  // black, its ParentColor children with it, and a Ty control without a backdrop yet painted its
  // corners black. A picture background hands the colour back (clDefault), as no background does.
  for designing := False to True do
    for viaOverride := False to True do
      for withColor := False to True do
      begin
        tag := Format(' (designing=%s override=%s colour=%s)', [BoolToStr(designing, True),
          BoolToStr(viaOverride, True), BoolToStr(withColor, True)]);
        css := cPic;
        if withColor then css := 'background: #336699; ' + css;
        ctl := TTyStyleController.Create(nil);
        f := NewForm;
        try
          if designing then f.ForceDesigning;
          btn := TTyButton.Create(f);
          btn.Parent := f;
          btn.SetBounds(10, 10, 60, 24);
          if viaOverride then
          begin
            ctl.LoadThemeCss('TyForm { background: #F0F0F0; }');
            f.Controller := ctl;
            f.StyleOverride := css;
          end
          else
          begin
            ctl.LoadThemeCss('TyForm { ' + css + ' }');
            f.Controller := ctl;
          end;
          AssertTrue('setup: a picture' + tag,
            f.CurrentStyle.Background.Kind in [tfkImage, tfkNineSlice]);
          AssertTrue('Color handed back, not black: ' + ColStr(f.Color) + tag, f.Color = clDefault);
          AssertFalse('nothing written' + tag, HasProp(Dump(f), '', 'Color'));
          AssertTrue('resolved' + tag,
            TyResolveParentBgFill(btn, Rect(0, 0, btn.Width, btn.Height), fill, True));
          AssertFalse('a Ty control''s parent fill is not black' + tag,
            ColStr(TyColorToLCL(fill.Color)) = '#000000');
        finally
          f.Free;
          ctl.Free;
        end;
      end;
  // solid -> picture -> solid
  ctl := TTyStyleController.Create(nil);
  f := NewForm;
  try
    ctl.LoadThemeCss('TyForm { background: #102030; }');
    f.Controller := ctl;
    AssertEquals('solid', ColStr(Hex($10, $20, $30)), ColStr(f.Color));
    ctl.LoadThemeCss('TyForm { background: #336699; ' + cPic + ' }');
    AssertTrue('picture: handed back ' + ColStr(f.Color), f.Color = clDefault);
    ctl.LoadThemeCss('TyForm { background: #405060; }');
    AssertEquals('solid again', ColStr(Hex($40, $50, $60)), ColStr(f.Color));
  finally
    f.Free;
    ctl.Free;
  end;
end;

{ ===== #565: the title bar's height ======================================== }

function ModernController(AOwner: TComponent = nil): TTyStyleController;
begin
  Result := TTyStyleController.Create(AOwner);
  Result.Name := 'Ctl1';
  Result.Density := tdModern;
  Result.LoadThemeCss('TyForm { background: #F0F0F0; }');
  Result.LoadThemeCssAdditive(':root { --titlebar-height: 40px; }');   // over the density pack's
end;

type
  TControlCrack = class(TControl);

  { An application's handler that sets the form's Color once, from an event the theme switch
    itself fires. }
  TColorInHandler = class
  public
    Form: TTyForm;
    Armed, Fired: Boolean;
    procedure Resized(Sender: TObject);
  end;

procedure TColorInHandler.Resized(Sender: TObject);
begin
  if Armed and not Fired then
  begin
    Fired := True;
    Form.Color := clRed;
  end;
end;

const
  cAncestorLfm =
    'object DesignForm1: TDesignForm' + LineEnding +
    '  Left = 0' + LineEnding +
    '  Top = 0' + LineEnding +
    '  Width = 300' + LineEnding +
    '  Height = 200' + LineEnding +
    '  StyleOverride = ''background: #102030;''' + LineEnding +
    'end' + LineEnding;

function DescendantDump(AForm, AAncestor: TComponent): string;
var
  bin, txt: TMemoryStream;
begin
  bin := TMemoryStream.Create;
  txt := TMemoryStream.Create;
  try
    bin.WriteDescendent(AForm, AAncestor);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    SetString(Result, PChar(txt.Memory), txt.Size);
  finally
    txt.Free;
    bin.Free;
  end;
end;

procedure TFormDesignTest.TestAnInheritedFormsOwnColorReadsBackConsistently;
var
  anc, d, g: TDesignForm;
  delta: string;
begin
  // Red when the pair an inherited form's file carries is inconsistent after reading: a
  // descendant whose own colour equals the ancestor's (its themed colour) gets only
  // 'ThemedColor = False' written -- the writer skips a Color equal to the ancestor's -- and,
  // read as InitInheritedComponent reads it (ancestor, then descendant, one Loaded at the end),
  // came back as ThemedColor False with Color clDefault: no colour of its own.
  anc := TDesignForm.CreateNew(nil);
  d := TDesignForm.CreateNew(nil);
  g := nil;
  try
    ReadInto(anc, cAncestorLfm);
    ReadInto(d, cAncestorLfm);
    AssertEquals('setup: the ancestor themed', ColStr(Hex($10, $20, $30)), ColStr(anc.Color));
    d.Color := Hex($10, $20, $30);   // the user picks the colour the form shows now
    AssertFalse('setup: the descendant''s own', d.ThemedColor);
    delta := DescendantDump(d, anc);
    AssertEquals('setup: only the flag written', 'ThemedColor = False', PropLine(delta, '', 'ThemedColor'));
    AssertFalse('setup: no Color written', HasProp(delta, '', 'Color'));
    g := TDesignForm.CreateNew(nil);
    BeginGlobalLoading;   // as InitInheritedComponent
    try
      ReadInto(g, cAncestorLfm);
      ReadInto(g, delta);
      NotifyGlobalLoading;
    finally
      EndGlobalLoading;
    end;
    AssertFalse('no own colour (clDefault) is not ThemedColor False: ' + ColStr(g.Color),
      (not g.ThemedColor) and (g.Color = clDefault));
    AssertTrue('ThemedColor again', g.ThemedColor);
    AssertEquals('themed: the colour the user had picked', ColStr(Hex($10, $20, $30)), ColStr(g.Color));
  finally
    g.Free;
    d.Free;
    anc.Free;
  end;
end;

procedure TFormDesignTest.TestAColorSetDuringAThemeSwitchIsKept;
var
  f: TDesignForm;
  ctl: TTyStyleController;
  h: TColorInHandler;
begin
  // Red when a Color the application sets from an event that fires inside the form's own
  // re-apply (here: the title bar's OnChangeBounds / OnResize, caused by its new height) is not
  // taken as the application's: ThemedColor stayed True and the colour step of the same re-apply
  // put the theme's colour over it.
  ctl := ModernController;
  f := NewForm;
  h := TColorInHandler.Create;
  try
    f.MakeTitleBar;
    f.Controller := ctl;
    h.Form := f;
    TControlCrack(f.TitleBar).OnChangeBounds := @h.Resized;   // the bar's new height
    TControlCrack(f.TitleBar).OnResize := @h.Resized;
    h.Armed := True;
    ctl.LoadThemeCssAdditive(':root { --titlebar-height: 44px; }');   // the bar grows: OnResize
    AssertTrue('setup: the handler ran during the switch', h.Fired);
    AssertEquals('the application''s colour kept', ColStr(clRed), ColStr(f.Color));
    AssertFalse('... as the application''s', f.ThemedColor);
  finally
    f.Free;
    ctl.Free;
    h.Free;
  end;
end;

procedure TFormDesignTest.TestTheBarHasItsRunTimeHeightInTheDesigner;
var
  f: TDesignForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  s: string;
begin
  // Red when the bar's height is derived at run time only (the designer showed the classic 32
  // under a modern theme), or when the derived height is written to the .lfm.
  ctl := ModernController;
  f := NewForm;
  try
    f.ForceDesigning;
    bar := f.MakeTitleBar;
    f.Controller := ctl;
    AssertEquals('setup: 96 PPI', 96, bar.Font.PixelsPerInch);
    AssertEquals('the density height in the designer', 40, bar.Height);
    s := Dump(f);
    AssertFalse('no Height for the bar: ' + PropLine(s, 'Bar1', 'Height'), HasProp(s, 'Bar1', 'Height'));
    AssertFalse('no TitleHeight for the form', HasProp(s, '', 'TitleHeight'));
    // the theme moves: so does the bar, still unwritten
    ctl.LoadThemeCssAdditive(':root { --titlebar-height: 44px; }');
    AssertEquals('follows the theme', 44, bar.Height);
    AssertFalse('still no Height', HasProp(Dump(f), 'Bar1', 'Height'));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestAPinnedTitleHeightIsWrittenAndReadBack;
var
  f, g: TDesignForm;
  ctl: TTyStyleController;
  s: string;
begin
  // Red when a pinned height is not written (the stored rule answering False for a pin).
  f := NewForm;
  g := nil;
  try
    f.ForceDesigning;
    ctl := ModernController(f);   // owned: streamed with the form
    f.MakeTitleBar;
    f.Controller := ctl;
    f.TitleHeight := 50;
    s := Dump(f);
    AssertEquals('TitleHeight written', 'TitleHeight = 50', PropLine(s, '', 'TitleHeight'));
    AssertEquals('the bar''s Height written', 'Height = 50', PropLine(s, 'Bar1', 'Height'));
    // round trip
    g := TDesignForm.CreateNew(nil);
    ReadInto(g, s);
    AssertNotNull('the bar read', g.TitleBar);
    AssertEquals('read back pinned', 50, g.TitleBar.Height);
    AssertEquals('TitleHeight', 50, g.TitleHeight);
  finally
    g.Free;
    f.Free;   // and the controller it owns
  end;
end;

procedure TFormDesignTest.TestSizingTheBarInTheDesignerSnapsBack;
var
  f: TDesignForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  s: string;
begin
  // Red when a height given to the bar itself in the designer pins the form's TitleHeight (the
  // pin-on-resize of Task 5): the bar's height IS the form's TitleHeight -- typed or dragged on
  // the bar it goes back to the theme's, as the width of an alTop control goes back to its
  // parent's; pinning is the form's TitleHeight.
  ctl := ModernController;
  f := NewForm;
  try
    f.ForceDesigning;
    bar := f.MakeTitleBar;
    f.Controller := ctl;
    AssertEquals('setup: 96 PPI', 96, bar.Font.PixelsPerInch);
    AssertEquals('setup: derived', 40, bar.Height);
    bar.Height := 60;   // the Object Inspector, or a drag of its edge
    AssertEquals('back to the derived height', 40, bar.Height);
    s := Dump(f);
    AssertFalse('TitleHeight not explicit: ' + PropLine(s, '', 'TitleHeight'), HasProp(s, '', 'TitleHeight'));
    AssertFalse('no Height for the bar', HasProp(s, 'Bar1', 'Height'));
    ctl.LoadThemeCssAdditive(':root { --titlebar-height: 44px; }');
    AssertEquals('still follows the theme', 44, bar.Height);
    // pinned with the form's TitleHeight: a height given to the bar does not move the pin
    f.TitleHeight := 50;
    bar.Height := 70;
    AssertEquals('the pin stands', 50, bar.Height);
    AssertEquals('TitleHeight', 50, f.TitleHeight);
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestAPaletteDropIsNotAPin;
var
  f: TDesignForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  s: string;
begin
  // Red when the rectangle drawn to drop the bar from the palette pins its height: the IDE
  // creates the bar (which the form takes as its title bar), parents it, then gives it the
  // drawn bounds (customformeditor.pp, SetBounds after the auto-association).
  ctl := ModernController;
  f := NewForm;
  try
    f.ForceDesigning;
    f.Controller := ctl;
    bar := TTyTitleBar.Create(f);
    bar.Name := 'Bar1';
    bar.Parent := f;
    AssertTrue('setup: the form took it', f.TitleBar = bar);
    bar.SetBounds(10, 10, 200, 60);
    AssertEquals('the derived height, not the drawn one', 40, bar.Height);
    s := Dump(f);
    AssertFalse('not pinned: ' + PropLine(s, '', 'TitleHeight'), HasProp(s, '', 'TitleHeight'));
    AssertFalse('no Height for the bar', HasProp(s, 'Bar1', 'Height'));
  finally
    f.Free;
    ctl.Free;
  end;
end;

procedure TFormDesignTest.TestTitleHeightZeroFollowsTheThemeAgain;
var
  f: TDesignForm;
  bar: TTyTitleBar;
  ctl: TTyStyleController;
  designing: Boolean;
  s: string;
begin
  // Red when an explicit TitleHeight cannot be taken back: nothing made it follow the theme
  // again, and TitleHeight := 0 gave the bar a height of 0.
  for designing := False to True do
  begin
    ctl := ModernController;
    f := NewForm;
    try
      if designing then f.ForceDesigning;
      bar := f.MakeTitleBar;
      f.Controller := ctl;
      f.TitleHeight := 50;
      AssertEquals('setup: pinned', 'TitleHeight = 50', PropLine(Dump(f), '', 'TitleHeight'));
      f.TitleHeight := 0;
      AssertEquals('0: the derived height again, designing=' + BoolToStr(designing, True), 40, bar.Height);
      s := Dump(f);
      AssertFalse('nothing stored: ' + PropLine(s, '', 'TitleHeight'), HasProp(s, '', 'TitleHeight'));
      AssertFalse('no Height for the bar', HasProp(s, 'Bar1', 'Height'));
      ctl.LoadThemeCssAdditive(':root { --titlebar-height: 44px; }');
      AssertEquals('follows the theme again', 44, bar.Height);
      f.TitleHeight := -1;   // as 0
      AssertEquals('a negative value is 0', 44, bar.Height);
    finally
      f.Free;
      ctl.Free;
    end;
  end;
end;

const
  cOldBarLfm =
    'object DesignForm1: TDesignForm' + LineEnding +
    '  Left = 0' + LineEnding +
    '  Top = 0' + LineEnding +
    '  Width = 320' + LineEnding +
    '  Height = 200' + LineEnding +
    '  Controller = Ctl1' + LineEnding +
    '  TitleBar = Bar1' + LineEnding +
    '  object Ctl1: TTyStyleController' + LineEnding +
    '    Density = tdModern' + LineEnding +
    '  end' + LineEnding +
    '  object Bar1: TTyTitleBar' + LineEnding +
    '    Left = 0' + LineEnding +
    '    Top = 0' + LineEnding +
    '    Width = 320' + LineEnding +
    '    Height = 32' + LineEnding +
    '    Align = alTop' + LineEnding +
    '  end' + LineEnding +
    'end' + LineEnding;

procedure TFormDesignTest.TestAnOldFormFileHeightIsNotAPin;
var
  f: TDesignForm;
  designing: Boolean;
begin
  // Red when a Height read from the form file counts as a pin (in the designer, or at run time
  // as before): an old .lfm with 'Height = 32' and no TitleHeight ends at the density height.
  for designing := False to True do
  begin
    f := TDesignForm.CreateNew(nil);
    try
      f.Font.PixelsPerInch := 96;
      if designing then f.ForceDesigning;
      ReadInto(f, cOldBarLfm);
      AssertNotNull('the bar read', f.TitleBar);
      AssertEquals('setup: 96 PPI', 96, f.TitleBar.Font.PixelsPerInch);
      { the modern density pack's --titlebar-height is 48 }
      AssertEquals('the density height, designing=' + BoolToStr(designing, True),
        48, f.TitleBar.Height);
      AssertFalse('not pinned: no TitleHeight written', HasProp(Dump(f), '', 'TitleHeight'));
    finally
      f.Free;
    end;
  end;
end;

procedure TFormDesignTest.TestOtherBarsWriteTheirHeightAsBefore;
var
  f: TDesignForm;
  plain: TForm;
  bar2, bar3: TTyTitleBar;
  ctl: TTyStyleController;
begin
  // Red when the stored rule drops the Height of a bar whose height is its own: a secondary bar
  // of a TTyForm, a bar on a plain TForm.
  ctl := ModernController;
  f := NewForm;
  plain := TForm.CreateNew(nil);
  try
    f.ForceDesigning;
    f.MakeTitleBar;
    f.Controller := ctl;
    bar2 := TTyTitleBar.Create(f);
    bar2.Name := 'Bar2';
    bar2.Parent := f;
    bar2.Align := alBottom;
    bar2.Height := 33;
    AssertTrue('setup: Bar2 is not the primary', f.TitleBar <> bar2);
    AssertEquals('a secondary bar: Height written', 'Height = 33', PropLine(Dump(f), 'Bar2', 'Height'));
    AssertFalse('... and no pin from it', HasProp(Dump(f), '', 'TitleHeight'));
    plain.Name := 'Plain1';
    bar3 := TTyTitleBar.Create(plain);
    bar3.Name := 'Bar3';
    bar3.Parent := plain;
    bar3.Height := 37;
    AssertEquals('a bar on a TForm: Height written', 'Height = 37', PropLine(Dump(plain), 'Bar3', 'Height'));
  finally
    plain.Free;
    f.Free;
    ctl.Free;
  end;
end;

{ ===== #568: the OS-follow poll ============================================= }

procedure TFormDesignTest.TestTheDefaultControllersFollowArmsThePoll;
var
  f, d, docked: TDesignForm;
  savedFollow: TTyThemeFollow;
  savedThemeMode: string;
  savedMode: TTySystemModeHook;
  savedAccent: TTySystemAccentHook;
begin
  // Red when the poll is armed for the form's own Controller only: a form themed by the
  // default controller never followed the OS while that controller asked to. And red when
  // UpdateFollowWatch arms it on Lazarus's docked designer surface (csDesignInstance, the root's
  // csDesigning cleared): ThemeChanged's own csDesigning guard lets that one through, so only
  // UpdateFollowWatch's check keeps a timer off it. The change reaches the forms the way a real
  // one does, through the default controller's notification (Changed).
  savedFollow := TyDefaultController.Follow;
  savedThemeMode := TyDefaultController.Mode;
  savedMode := TySystemModeHook;
  savedAccent := TySystemAccentHook;
  TySystemModeHook := nil;     // an unreadable OS: following changes no theme
  TySystemAccentHook := nil;
  f := NewForm;
  d := NewForm;
  docked := NewForm;
  try
    d.ForceDesigning;
    docked.ForceDesigning;
    docked.MarkDesignInstance;
    docked.ForceDesigning(False);
    AssertTrue('precondition: no Controller', f.Controller = nil);
    TyDefaultController.Follow := tfManual;
    TyDefaultController.Changed;
    AssertFalse('manual: not armed', f.FollowArmed);
    TyDefaultController.Follow := tfFollowSystem;   // RefreshFromSystem: Changed
    AssertTrue('the default controller follows: armed', f.FollowArmed);
    AssertFalse('never in the designer', d.FollowArmed);
    AssertFalse('nor on the docked designer surface', docked.FollowArmed);
    TyDefaultController.Follow := tfManual;
    TyDefaultController.Changed;
    AssertFalse('manual again: disarmed', f.FollowArmed);
  finally
    docked.Free;
    d.Free;
    f.Free;
    { the default controller is shared by every suite in the process: what this changed is
      put back, nothing else is touched (no theme load) }
    TyDefaultController.Follow := savedFollow;
    TySystemModeHook := savedMode;
    TySystemAccentHook := savedAccent;
    if TyDefaultController.Mode <> savedThemeMode then
      TyDefaultController.Mode := savedThemeMode;
  end;
end;

{ ===== #709: a menu bar dropped in the designer ============================ }

type
  TDroppedBar = class(TTyMenuBar)
  public
    procedure MarkDesigning;
  end;

  { A control that has a menu bar of its own making, as a third party may. }
  TBarHost = class(TTyCustomControl)
  public
    Bar: TTyMenuBar;
    constructor Create(AOwner: TComponent); override;
  end;

procedure TDroppedBar.MarkDesigning;
begin
  SetDesigning(True);
end;

constructor TBarHost.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Bar := TTyMenuBar.Create(Self);
  Bar.Parent := Self;
end;

{ What the designer does with a component dropped from the palette, call for call. AWidth and
  AHeight are 0 for a click, the size drawn otherwise. }
function DropBar(AParent: TWinControl; const AName: string; X, Y: Integer; AWidth: Integer = 0;
  AHeight: Integer = 0): TDroppedBar;
var
  form: TComponent;
  ppi: Integer;
begin
  form := AParent;
  if form.Owner <> nil then form := form.Owner;
  ppi := (form as TCustomDesignControl).PixelsPerInch;
  Result := TDroppedBar(TDroppedBar.NewInstance);
  Result.DisableAutoSizing;
  Result.MarkDesigning;
  Result.Create(form);
  Result.Name := AName;
  if AWidth <= 0 then AWidth := MulDiv(5, ppi, 96);
  if (AWidth <= MulDiv(5, ppi, 96)) and (Result.Width > 5) then AWidth := MulDiv(Result.Width, ppi, 96);
  if AHeight <= 0 then AHeight := MulDiv(Result.Height, ppi, 96);
  Result.AutoAdjustLayout(lapAutoAdjustForDPI, 96, ppi, 0, 0);
  Result.SetBounds(X, Y, AWidth, AHeight);
  Result.Parent := AParent;
  Result.EnableAutoSizing;
  Result.Visible := True;
end;

function AddMainMenu(AOwner: TComponent; const AName: string; ATops: Integer = 2): TMainMenu;
var
  i: Integer;
  it: TMenuItem;
begin
  Result := TMainMenu.Create(AOwner);
  Result.Name := AName;
  for i := 1 to ATops do
  begin
    it := TMenuItem.Create(AOwner);
    it.Caption := 'Entry' + IntToStr(i);
    Result.Items.Add(it);
  end;
end;

procedure TMenuBarDropTest.Pasted(Component: TComponent);
begin
  if Component is TTyMenuBar then FPasted := TTyMenuBar(Component);
end;

procedure TMenuBarDropTest.ABarDroppedOnTheFormLiesAlongItsTop;
var
  f: TDesignForm;
  bar: TTyMenuBar;
  s: string;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    f.MakeTitleBar;
    bar := DropBar(f, 'MenuBar1', 40, 90);
    AssertTrue('along the top', bar.Align = alTop);
    s := Dump(f);
    AssertEquals('and saved so', 'Align = alTop', PropLine(s, 'MenuBar1', 'Align'));
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.ABarDroppedOnAnOldFormsSurfaceDoesToo;
var
  f: TDesignForm;
  body: TTyCustomFormSurface;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    body := TTyCustomFormSurface.Create(f);
    body.Name := 'Surface';
    body.Parent := f;
    AssertTrue(DropBar(body, 'MenuBar1', 40, 90).Align = alTop);
  finally
    f.Free;
  end;
end;

type
  TPlainForm = class(TForm)
  public
    procedure ForceDesigning;
  end;

procedure TPlainForm.ForceDesigning;
begin
  SetDesigning(True, False);
end;

procedure TMenuBarDropTest.ABarDroppedOnAPlainFormDoesToo;
var
  f: TPlainForm;
begin
  f := TPlainForm.CreateNew(nil);
  try
    f.ForceDesigning;
    AssertTrue(DropBar(f, 'MenuBar1', 40, 90).Align = alTop);
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.ABarDroppedElsewhereCanBeSeen;
var
  f: TDesignForm;
  bar: TTyMenuBar;
  pnl: TPanel;
  title: TTyTitleBar;
begin
  f := NewForm(600, 400);
  try
    f.ForceDesigning;
    title := f.MakeTitleBar;
    pnl := TPanel.Create(f);
    pnl.Parent := f;
    pnl.SetBounds(0, 60, 500, 200);
    bar := DropBar(pnl, 'MenuBar1', 40, 90);
    AssertTrue('on a panel it stays where it was dropped',
      (bar.Align = alNone) and (bar.Left = 40) and (bar.Top = 90));
    AssertTrue(Format('wide enough to see and grab (%d)', [bar.Width]), bar.Width >= 150);
    bar := DropBar(title, 'MenuBar2', 40, 2);
    AssertTrue('on a title bar too', (bar.Align = alNone) and (bar.Width >= 150));
    f.PixelsPerInch := 144;
    f.Font.PixelsPerInch := 144;
    pnl.Font.PixelsPerInch := 144;
    bar := DropBar(pnl, 'MenuBar3', 40, 90);
    AssertEquals('setup: the designer made it for 150%', 144, bar.Font.PixelsPerInch);
    AssertEquals('as wide at 150%', MulDiv(TyMenuBarDroppedWidth, 144, 96), bar.Width);
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.ABarWithALongMenuIsAsWideAsItsMenu;
var
  f: TDesignForm;
  bar: TTyMenuBar;
  pnl: TPanel;
begin
  f := NewForm(900, 400);
  try
    f.ForceDesigning;
    AddMainMenu(f, 'MainMenu1', 12);
    pnl := TPanel.Create(f);
    pnl.Parent := f;
    pnl.SetBounds(0, 60, 900, 200);
    bar := DropBar(pnl, 'MenuBar1', 0, 0);
    AssertTrue('setup: a menu longer than a bar without one',
      bar.TopLeftForTest(12, 96) > 300);
    AssertTrue('every entry shows', bar.Width >= bar.TopLeftForTest(12, 96));
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.AWidthDrawnWithTheMouseIsKept;
var
  f: TDesignForm;
  bar: TTyMenuBar;
  pnl: TPanel;
begin
  f := NewForm(900, 400);
  try
    f.ForceDesigning;
    pnl := TPanel.Create(f);
    pnl.Parent := f;
    pnl.SetBounds(0, 60, 900, 200);
    bar := DropBar(pnl, 'MenuBar1', 10, 10, 90, 30);
    AssertEquals(90, bar.Width);
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.TheFormTakesTheBarAsItsMenuBar;
var
  f: TDesignForm;
  bar: TTyMenuBar;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    bar := DropBar(f, 'MenuBar1', 40, 90);
    AssertSame('the form''s menu bar', bar, f.MenuBar);
    AssertEquals('and saved so', 'MenuBar = MenuBar1', PropLine(Dump(f), '', 'MenuBar'));
    bar.Free;                      // deleted again, or the drop undone
    AssertTrue('gone with the bar', f.MenuBar = nil);
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.TheFormKeepsTheMenuBarItHas;
var
  f: TDesignForm;
  bar: TTyMenuBar;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    bar := DropBar(f, 'MenuBar1', 40, 90);
    DropBar(f, 'MenuBar2', 40, 120);
    AssertSame(bar, f.MenuBar);
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.TheBarTakesTheFormsOnlyMainMenu;
var
  f: TDesignForm;
  bar: TTyMenuBar;
  menu: TMainMenu;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    bar := DropBar(f, 'MenuBar1', 40, 90);
    AssertTrue('setup: none to take', bar.Menu = nil);
    bar.Free;
    menu := AddMainMenu(f, 'MainMenu1');
    bar := DropBar(f, 'MenuBar1', 40, 90);
    AssertSame('the menu of the form', menu, bar.Menu);
    AssertEquals('and saved so', 'Menu = MainMenu1', PropLine(Dump(f), 'MenuBar1', 'Menu'));
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.AmongSeveralMainMenusTheBarTakesNone;
var
  f: TDesignForm;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    AddMainMenu(f, 'MainMenu1');
    AddMainMenu(f, 'MainMenu2');
    AssertTrue(DropBar(f, 'MenuBar1', 40, 90).Menu = nil);
  finally
    f.Free;
  end;
end;

{ The designer pastes, and undoes a deletion, by reading the component from a stream into the
  form that is there. }
procedure TMenuBarDropTest.APastedBarKeepsWhatItWasSavedWith;
var
  f: TDesignForm;
  txt, bin: TStringStream;
  r: TReader;
begin
  RegisterClass(TTyMenuBar);
  f := NewForm;
  txt := TStringStream.Create(
    'object MenuBar7: TTyMenuBar' + LineEnding
    + '  Left = 12' + LineEnding
    + '  Height = 26' + LineEnding
    + '  Top = 70' + LineEnding
    + '  Width = 15' + LineEnding
    + 'end' + LineEnding);
  bin := TStringStream.Create('');
  try
    f.ForceDesigning;
    AddMainMenu(f, 'MainMenu1');
    ObjectTextToBinary(txt, bin);
    bin.WriteByte(0);              // the end of the list of components, as the designer writes it
    bin.Position := 0;
    f.DisableAutoSizing;           // as the designer does while it pastes
    r := TReader.Create(bin, 4096);
    try
      FPasted := nil;
      r.ReadComponents(f, f, @Pasted);
    finally
      r.Free;
      f.EnableAutoSizing;
    end;
    AssertTrue('setup: read', (FPasted <> nil) and (FPasted.Parent = f)
      and (csDesigning in FPasted.ComponentState));
    AssertEquals('its place', 'alNone 12,70', Format('%s %d,%d', [GetEnumName(TypeInfo(TAlign),
      Ord(FPasted.Align)), FPasted.Left, FPasted.Top]));
    AssertEquals('its width', 15, FPasted.Width);
    AssertTrue('no menu, as it was saved', FPasted.Menu = nil);
    AssertSame('a form without a menu bar takes it, so that undoing a deletion brings it back',
      FPasted, f.MenuBar);
  finally
    bin.Free;
    txt.Free;
    f.Free;
  end;
end;

procedure TMenuBarDropTest.AFormThatIsReadStaysAsItWasSaved;
const
  cLfm = 'object DesignForm1: TDesignForm' + LineEnding
    + '  Left = 0' + LineEnding
    + '  Height = 200' + LineEnding
    + '  Top = 0' + LineEnding
    + '  Width = 300' + LineEnding
    + '  object MenuBar1: TTyMenuBar' + LineEnding
    + '    Left = 30' + LineEnding
    + '    Height = 26' + LineEnding
    + '    Top = 90' + LineEnding
    + '    Width = 200' + LineEnding
    + '  end' + LineEnding
    + '  object MainMenu1: TMainMenu' + LineEnding
    + '  end' + LineEnding
    + 'end' + LineEnding;
var
  f: TDesignForm;
  bar: TTyMenuBar;
  designing: Boolean;
begin
  RegisterClass(TTyMenuBar);
  RegisterClass(TMainMenu);
  for designing := False to True do
  begin
    f := NewForm;
    try
      if designing then f.ForceDesigning;
      ReadInto(f, cLfm);
      bar := f.FindComponent('MenuBar1') as TTyMenuBar;
      AssertTrue('where it was saved', (bar.Align = alNone) and (bar.Left = 30) and (bar.Top = 90)
        and (bar.Width = 200));
      AssertTrue('without a menu', bar.Menu = nil);
      AssertTrue('and the form without a menu bar', f.MenuBar = nil);
      AssertFalse('saved again without an Align', HasProp(Dump(f), 'MenuBar1', 'Align'));
    finally
      f.Free;
    end;
  end;
end;

procedure TMenuBarDropTest.ABarMovedToTheFormInTheDesignerStaysAsItIs;
var
  f: TDesignForm;
  bar: TTyMenuBar;
  pnl: TPanel;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    pnl := TPanel.Create(f);
    pnl.Parent := f;
    bar := DropBar(pnl, 'MenuBar1', 10, 10, 90, 30);
    bar.Parent := f;
    AssertTrue('no longer a drop', bar.Align = alNone);
    AssertEquals(90, bar.Width);
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.ABarInsideAnotherControlIsLeftAlone;
var
  f: TDesignForm;
  host: TBarHost;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    AddMainMenu(f, 'MainMenu1');
    host := TBarHost.Create(f);
    host.Parent := f;
    AssertTrue('setup: designed with the form', csDesigning in host.Bar.ComponentState);
    AssertEquals('as wide as its maker left it', 0, host.Bar.Width);
    AssertTrue('not the form''s', f.MenuBar = nil);
  finally
    f.Free;
  end;
end;

{ A form class whose own code makes a bar: the designer runs that code while it reads the form. }
procedure TMenuBarDropTest.ABarMadeWhileTheFormIsReadIsLeftAlone;
var
  f: TDesignForm;
  bar: TTyMenuBar;
begin
  f := NewForm;
  try
    f.ForceDesigning;
    AddMainMenu(f, 'MainMenu1');
    f.MarkLoading;
    bar := TTyMenuBar.Create(f);
    bar.Parent := f;
    AssertTrue('setup: designed with the form', csDesigning in bar.ComponentState);
    AssertTrue('no place', bar.Align = alNone);
    AssertTrue('no menu', bar.Menu = nil);
    AssertTrue('no menu bar', f.MenuBar = nil);
  finally
    f.Free;
  end;
end;

procedure TMenuBarDropTest.AtRunTimeNothingHappensByItself;
var
  f: TDesignForm;
  bar: TTyMenuBar;
begin
  f := NewForm;
  try
    AddMainMenu(f, 'MainMenu1');
    bar := TTyMenuBar.Create(f);
    bar.Parent := f;
    AssertTrue('no place', bar.Align = alNone);
    AssertEquals('no width', 0, bar.Width);
    AssertTrue('no menu', bar.Menu = nil);
    AssertTrue('no menu bar', f.MenuBar = nil);
  finally
    f.Free;
  end;
end;

initialization
  RegisterTest(TFormDesignTest);
  RegisterTest(TMenuBarDropTest);

end.
