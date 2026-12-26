unit test.accordion.scroll;
{$mode objfpc}{$H+}

{ #480: a stack of sections taller than its accordion scrolls.

  Every section at its least (header + MinBodyHeight) and still too many: the stack is taller
  than the room, a vertical TTyScrollBar sits flush at the trailing edge and the sections give
  it their width. ScrollTo, the bar, the wheel and a section focused from the keyboard move the
  stack; once it fits again the bar goes and the offset is 0. The form has no handle, so the
  stack is laid out on request (Lay), as in test.accordion. }

interface

uses
  Classes, SysUtils, Types, Graphics, Forms, Controls, ComCtrls, LCLType, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.ScrollBar,
  tyControls.ExPanel, tyControls.Accordion;

type
  TAccScrollProbe = class(TTyAccordion)
  public
    Animates: Boolean;
    function CanAnimate: Boolean; override;
    procedure Step(AMs: Integer);
    procedure Lay;
    procedure Wheel(ADelta: Integer);
    procedure Focus(ASection: TTyCustomExPanel);
  end;

  TAccordionScrollTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FAcc: TAccScrollProbe;
    FSecs: array of TTyExPanel;
    procedure Sections(ACount: Integer);
    { twelve of uneven heights, which are rounded each for itself, a few pixels apart }
    procedure ALongStack;
    procedure ToDensity(AFrom, ATo: Integer);
    { the first section of which something is in view }
    function AtTheTop: Integer;
    { the form shows, off the screen: LCL lays out, and gives an aligned stack its height, as for a
      user }
    procedure ShowForm;
    function Place: string;
    procedure CheckTheTopStays;
    procedure CheckDpiChange;
    function Thick: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure AStackThatFitsHasNoBar;
    procedure AStackTooTallShowsABarAtTheTrailingEdge;
    procedure TheSectionsGiveTheBarTheirWidth;
    procedure ScrollToMovesTheSections;
    procedure ScrollToIsClamped;
    procedure TheBarFollowsAndDrivesTheOffset;
    procedure TheWheelScrollsTheStack;
    procedure TheWheelDoesNothingWhenItFits;
    procedure WhenItFitsAgainTheBarGoes;
    procedure TheBarIsNotASection;
    procedure RightToLeftTheBarIsOnTheLeft;
    procedure AFocusedSectionIsScrolledIntoView;
    procedure OnlyItsOwnBarIsEmbedded;
    procedure TheRangeHasTheGapsInIt;
    procedure WithAGapAStackThatFittedScrolls;
    procedure ADpiChangeDoesNotScrollOnTheWay;
    procedure NorWithTheFontOfTheForm;
    procedure TheSectionAtTheTopStaysThere;
    procedure AlsoWithTheFontOfTheForm;
    procedure AlsoInTheGapAboveIt;
    procedure AlsoWithItsLastPixelInView;
    procedure AndWithoutThatSectionAboutTheSamePlace;
    procedure TheEndStaysTheEnd;
    procedure TheSectionAtTheTopGoesBeforeTheEnd;
    procedure AnAnimationGoesOnWhereItWas;
    procedure OnTheOtherMonitorAnAnimationStartsWhereItIs;
    procedure AStackThatFitsThereStartsAtTheTopAgain;
    procedure AStackThatFittedHereStartsAtTheTop;
    procedure AnAlignedStackKeepsItsPlaceToo;
    procedure AlsoOnAPageThatDoesNotShow;
    procedure AndOnAFormThatWasHidden;
    procedure ScrolledSinceItStaysThere;
    procedure FreedRightAfterwardsNothingComesBack;
    procedure AfterwardsAWindowIsJustAWindow;
    procedure OnADenserFormItKeepsItsPlaceToo;
  end;

implementation

type
  TSecFont = class(TTyExPanel);   // reaches the protected ParentFont

function TAccScrollProbe.CanAnimate: Boolean;
begin
  Result := Animates;
end;

procedure TAccScrollProbe.Step(AMs: Integer);
begin
  AnimationStep(AMs);
end;

procedure TAccScrollProbe.Lay;
var
  r: TRect;
begin
  r := ClientRect;
  AlignControls(nil, r);
end;

procedure TAccScrollProbe.Wheel(ADelta: Integer);
begin
  DoMouseWheel([], ADelta, Point(10, 10));
end;

procedure TAccScrollProbe.Focus(ASection: TTyCustomExPanel);
begin
  FocusSection(ASection);
end;

procedure TAccordionScrollTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Font.PixelsPerInch := 96;
  FForm.SetBounds(0, 0, 400, 600);
  FCtl := TTyStyleController.Create(FForm);
  FAcc := TAccScrollProbe.Create(FForm);
  FAcc.Parent := FForm;
  FAcc.Controller := FCtl;
  FAcc.Font.PixelsPerInch := 96;
  { no strips and no frame, so the arithmetic below is the sections' alone }
  FAcc.StyleOverride := '--accordion-splitter-size: 0px; border-width: 0;';
  FAcc.MinBodyHeight := 100;
  FAcc.SetBounds(0, 0, 200, 300);
  FSecs := nil;
end;

procedure TAccordionScrollTest.TearDown;
begin
  FForm.Free;
end;

{ ACount sections, header 20, so each is at least 120 high. }
procedure TAccordionScrollTest.Sections(ACount: Integer);
var
  i: Integer;
begin
  SetLength(FSecs, ACount);
  for i := 0 to ACount - 1 do
  begin
    FSecs[i] := TTyExPanel.Create(FForm);
    FSecs[i].Name := 'Sec' + IntToStr(i);
    FSecs[i].Parent := FAcc;
    FSecs[i].Controller := FCtl;
    FSecs[i].Font.PixelsPerInch := 96;
    FSecs[i].HeaderHeight := 20;
    FSecs[i].AnimationDuration := 0;
    FSecs[i].ExpandedHeight := 100;
  end;
  FAcc.Lay;
end;

function TAccordionScrollTest.Thick: Integer;
begin
  Result := FCtl.Metric('--scrollbar-size', TyScrollbarSize);
end;

procedure TAccordionScrollTest.AStackThatFitsHasNoBar;
begin
  Sections(2);   // 240 in 300
  AssertEquals('nothing to scroll', 0, FAcc.ScrollMax);
  AssertTrue('no bar in view', (FAcc.ScrollBar = nil) or not FAcc.ScrollBar.Visible);
  AssertEquals('the sections take the whole width', 200, FSecs[0].Width);
end;

procedure TAccordionScrollTest.AStackTooTallShowsABarAtTheTrailingEdge;
var
  bar: TTyScrollBar;
begin
  Sections(4);   // 480 in 300
  AssertEquals('the stack is 180 too tall', 180, FAcc.ScrollMax);
  bar := FAcc.ScrollBar;
  AssertNotNull('a bar', bar);
  AssertTrue('in view', bar.Visible);
  AssertTrue('vertical', bar.Kind = sbVertical);
  AssertEquals('flush at the trailing edge', 200 - Thick, bar.Left);
  AssertEquals('as wide as the theme''s scroll bar', Thick, bar.Width);
  AssertEquals('the whole height', 300, bar.Height);
  AssertEquals('its range is the overflow', 180, bar.Max);
  AssertEquals('a page is the room', 300, bar.PageSize);
end;

procedure TAccordionScrollTest.TheSectionsGiveTheBarTheirWidth;
var
  i: Integer;
begin
  Sections(4);
  for i := 0 to 3 do
    AssertEquals('section ' + IntToStr(i), 200 - Thick, FSecs[i].Width);
  AssertEquals('each at its least', 120, FSecs[0].Height);
  AssertEquals('stacked from the top', 0, FSecs[0].Top);
  AssertEquals(360, FSecs[3].Top);
end;

procedure TAccordionScrollTest.ScrollToMovesTheSections;
begin
  Sections(4);
  FAcc.ScrollTo(50);
  AssertEquals(50, FAcc.ScrollY);
  AssertEquals('the first section went up', -50, FSecs[0].Top);
  AssertEquals('and so did the last', 310, FSecs[3].Top);
  AssertEquals('the thumb with them', 50, FAcc.ScrollBar.Position);
end;

procedure TAccordionScrollTest.ScrollToIsClamped;
begin
  Sections(4);
  FAcc.ScrollTo(1000);
  AssertEquals('no further than the overflow', 180, FAcc.ScrollY);
  AssertEquals('the last section ends at the bottom', 300, FSecs[3].Top + FSecs[3].Height);
  FAcc.ScrollTo(-5);
  AssertEquals('nor before the start', 0, FAcc.ScrollY);
end;

procedure TAccordionScrollTest.TheBarFollowsAndDrivesTheOffset;
begin
  Sections(4);
  FAcc.ScrollBar.Position := 70;
  AssertEquals('the bar scrolls the stack', 70, FAcc.ScrollY);
  AssertEquals(-70, FSecs[0].Top);
end;

procedure TAccordionScrollTest.TheWheelScrollsTheStack;
begin
  Sections(4);
  FAcc.Wheel(-120);
  AssertEquals('a notch down is three bar thicknesses', 3 * Thick, FAcc.ScrollY);
  FAcc.Wheel(120);
  AssertEquals('and back', 0, FAcc.ScrollY);
end;

procedure TAccordionScrollTest.TheWheelDoesNothingWhenItFits;
begin
  Sections(2);
  FAcc.Wheel(-120);
  AssertEquals(0, FAcc.ScrollY);
  AssertEquals(0, FSecs[0].Top);
end;

procedure TAccordionScrollTest.WhenItFitsAgainTheBarGoes;
begin
  Sections(4);
  FAcc.ScrollTo(100);
  FSecs[1].Collapsed := True;
  FSecs[2].Collapsed := True;
  FAcc.Lay;
  AssertEquals('120 + 20 + 20 + 120 fits in 300', 0, FAcc.ScrollMax);
  AssertEquals('the offset is back at 0', 0, FAcc.ScrollY);
  AssertFalse('the bar is gone', FAcc.ScrollBar.Visible);
  AssertEquals('the first section is at the top again', 0, FSecs[0].Top);
  AssertEquals('and takes the whole width', 200, FSecs[0].Width);
end;

procedure TAccordionScrollTest.TheBarIsNotASection;
begin
  Sections(4);
  AssertEquals('four sections, the bar not among them', 4, FAcc.SectionCount);
  AssertTrue('the bar is not a neighbour', FAcc.NeighbourSection(FSecs[3], True) = nil);
  FAcc.StyleOverride := '--accordion-splitter-size: 4px; border-width: 0;';
  FAcc.Lay;
  AssertEquals('strips between the four, none for the bar', 3, FAcc.SplitterCount);
  AssertEquals('a strip stops at the bar', 200 - Thick, FAcc.SplitterRect(0).Right);
end;

procedure TAccordionScrollTest.RightToLeftTheBarIsOnTheLeft;
begin
  FAcc.BiDiMode := bdRightToLeft;
  Sections(4);
  AssertEquals('the bar at the left edge', 0, FAcc.ScrollBar.Left);
  AssertEquals('the sections after it', Thick, FSecs[0].Left);
  AssertEquals(200 - Thick, FSecs[0].Width);
end;

procedure TAccordionScrollTest.AFocusedSectionIsScrolledIntoView;
begin
  Sections(4);
  FAcc.Focus(FSecs[3]);
  AssertEquals('the last section''s bottom is at the room''s', 300,
    FSecs[3].Top + FSecs[3].Height);
  FAcc.Focus(FSecs[0]);
  AssertEquals('and back up to the first', 0, FSecs[0].Top);
  FAcc.Focus(FSecs[1]);
  AssertEquals('one in view is left where it is', 120, FSecs[1].Top);
end;

procedure TAccordionScrollTest.OnlyItsOwnBarIsEmbedded;
var
  stray: TTyScrollBar;
  host: ITyScrollBarFrameHost;
begin
  Sections(4);
  AssertTrue(Supports(FAcc, ITyScrollBarFrameHost, host));
  AssertTrue('its bar', host.EmbedsScrollBar(FAcc.ScrollBar));
  stray := TTyScrollBar.Create(FForm);
  AssertFalse('not another', host.EmbedsScrollBar(stray));
end;

procedure TAccordionScrollTest.TheRangeHasTheGapsInIt;
begin
  Sections(4);   // 480 in 300
  FAcc.Spacing := 10;
  AssertEquals('480 and three gaps of 10, less 300', 210, FAcc.ScrollMax);
  AssertEquals('the bar goes as far', 210, FAcc.ScrollBar.Max);
  FAcc.ScrollTo(1000);
  AssertEquals('scrolled down, the last section ends at the bottom', 300,
    FSecs[3].Top + FSecs[3].Height);
  AssertEquals('a gap above it', 10, FSecs[3].Top - (FSecs[2].Top + FSecs[2].Height));
  { the section is scrolled to, not the gap beside it }
  FAcc.ScrollTo(0);
  FAcc.Focus(FSecs[2]);
  AssertEquals('the third section''s bottom is at the room''s', 300,
    FSecs[2].Top + FSecs[2].Height);
  AssertEquals('3 x 120 and two gaps, less 300', 80, FAcc.ScrollY);
  FAcc.ScrollTo(210);
  FAcc.Focus(FSecs[1]);
  AssertEquals('and back up: the second one''s header is at the top', 0, FSecs[1].Top);
  AssertEquals('one section and one gap down', 130, FAcc.ScrollY);
  { no gap any more: the range shrinks, and the offset with it }
  FAcc.ScrollTo(210);
  FAcc.Spacing := 0;
  AssertEquals(180, FAcc.ScrollMax);
  AssertEquals('not further than the range', 180, FAcc.ScrollY);
  AssertEquals(300, FSecs[3].Top + FSecs[3].Height);
end;

procedure TAccordionScrollTest.WithAGapAStackThatFittedScrolls;
begin
  FAcc.Height := 250;
  Sections(2);   // 240 in 250
  AssertEquals('setup: it fits', 0, FAcc.ScrollMax);
  FAcc.Spacing := 10;
  AssertEquals('exactly full: no bar', 0, FAcc.ScrollMax);
  FAcc.Spacing := 11;
  AssertEquals('one too many', 1, FAcc.ScrollMax);
  AssertTrue('and a bar', FAcc.ScrollBar.Visible);
  AssertEquals('the sections give it their width', 200 - Thick, FSecs[0].Width);
  FAcc.Spacing := -1;
  AssertEquals('the gap gone, the bar goes', 0, FAcc.ScrollMax);
  AssertFalse(FAcc.ScrollBar.Visible);
end;

procedure TAccordionScrollTest.CheckDpiChange;
begin
  { LCL scales the sections first and the stack after them. Laid out in between, the sections of
    150 % did not fit the stack of 100 %. }
  FAcc.Spacing := 10;
  AssertTrue('setup: 2 x 120 and a gap in 300 has no bar', FAcc.ScrollBar = nil);
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 400, 600);
  AssertTrue('to 150 %: no bar was made', FAcc.ScrollBar = nil);
  FAcc.Lay;
  AssertTrue('and none is needed', FAcc.ScrollBar = nil);
  AssertEquals('it fills the stack', FAcc.Height, FSecs[1].Top + FSecs[1].Height);
  { and back: the sections of 100 % fitted the stack of 150 %, and the offset was gone }
  FAcc.Height := 300;
  FAcc.Lay;
  AssertEquals('setup: 2 x 180 and a gap of 15 in 300', 75, FAcc.ScrollMax);
  FAcc.ScrollTo(40);
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 144, 96, 600, 400);
  FAcc.Lay;
  AssertEquals('setup: 2 x 120 and a gap of 10 in 200', 50, FAcc.ScrollMax);
  { #737: 40 of the 180 of a section are 27 of its 120 }
  AssertEquals('still scrolled as far down the first section', 27, FAcc.ScrollY);
end;

procedure TAccordionScrollTest.ADpiChangeDoesNotScrollOnTheWay;
begin
  Sections(2);
  CheckDpiChange;
end;

procedure TAccordionScrollTest.NorWithTheFontOfTheForm;
begin
  { the usual case: the new resolution comes with the form's font, after everybody's bounds }
  Sections(2);
  FAcc.ParentFont := True;
  TSecFont(FSecs[0]).ParentFont := True;
  TSecFont(FSecs[1]).ParentFont := True;
  FAcc.Lay;
  CheckDpiChange;
end;

procedure TAccordionScrollTest.ALongStack;
var
  i: Integer;
begin
  Sections(12);
  for i := 0 to High(FSecs) do FSecs[i].HeaderHeight := 21 + 2 * (i mod 3);
  FSecs[3].Collapsed := True;
  FAcc.Spacing := 7;
  FAcc.MinBodyHeight := 61;
  FAcc.Lay;
end;

procedure TAccordionScrollTest.ToDensity(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, FForm.Width,
    MulDiv(FForm.Width, ATo, AFrom));
end;

function TAccordionScrollTest.AtTheTop: Integer;
begin
  for Result := 0 to High(FSecs) do
    if FSecs[Result].Top + FSecs[Result].Height > 0 then Exit;
  Result := -1;
end;

{ #737. The offset was left as it was, 40 px of 150 % on a stack of 100 %; and scaled by the factor
  it is still off, down a stack where every section is rounded for itself. }
procedure TAccordionScrollTest.CheckTheTopStays;
const
  CDensities: array[0..3] of Integer = (120, 144, 168, 192);
var
  i, d, into, was: Integer;
  s: string;
begin
  for i := 1 to 6 do
    for into := 0 to 1 do
    begin
      FAcc.ScrollTo(FSecs[i].Top + FAcc.ScrollY + into * (FSecs[i].Height div 2));
      was := FAcc.ScrollY;
      AssertEquals('setup', i, AtTheTop);
      for d := 0 to High(CDensities) do
      begin
        s := Format('section %d, %d down it, at %d: ', [i, -FSecs[i].Top, CDensities[d]]);
        ToDensity(96, CDensities[d]);
        AssertEquals(s + 'the same section', i, AtTheTop);
        AssertTrue(s + Format('as far down it (%d of %d)', [-FSecs[i].Top, FSecs[i].Height]),
          Abs(-FSecs[i].Top - into * FSecs[i].Height / 2) <= 1);
        if into = 0 then AssertEquals(s + 'at its very top', 0, FSecs[i].Top);
        { LCL has scaled their places too; it is the stack that has to know of it }
        AssertEquals(s + 'the offset the sections are at', -FSecs[0].Top, FAcc.ScrollY);
        AssertEquals(s + 'the bar with it', FAcc.ScrollY, FAcc.ScrollBar.Position);
        ToDensity(CDensities[d], 96);
        AssertEquals(s + 'and back', was, FAcc.ScrollY);
      end;
    end;
end;

procedure TAccordionScrollTest.TheSectionAtTheTopStaysThere;
begin
  ALongStack;
  FAcc.Font.Italic := True;   // a font of its own: nothing comes after its own part of the pass
  AssertFalse('setup', FAcc.ParentFont);
  FAcc.Lay;
  CheckTheTopStays;
end;

procedure TAccordionScrollTest.AlsoWithTheFontOfTheForm;
var
  i: Integer;
begin
  ALongStack;
  FAcc.ParentFont := True;
  for i := 0 to High(FSecs) do TSecFont(FSecs[i]).ParentFont := True;
  FAcc.Lay;
  CheckTheTopStays;
end;

procedure TAccordionScrollTest.AlsoInTheGapAboveIt;
var
  gap, was: Integer;
begin
  ALongStack;
  FAcc.Spacing := 20;
  for gap := 1 to 20 do
  begin
    FAcc.ScrollTo(FSecs[5].Top + FAcc.ScrollY - gap);
    was := FAcc.ScrollY;
    AssertEquals('setup', 5, AtTheTop);
    ToDensity(96, 144);
    AssertEquals('nothing of the one before', 5, AtTheTop);
    AssertTrue(Format('%d is as much of the gap (%d)', [FSecs[5].Top, gap]),
      Abs(FSecs[5].Top - 1.5 * gap) <= 1);
    ToDensity(144, 96);
    AssertEquals('and back', was, FAcc.ScrollY);
  end;
  { a gap of 5 is 8 at 144 and 10 at 192, and 8 times the factor would be 11 }
  FAcc.Spacing := 5;
  ToDensity(96, 144);
  FAcc.ScrollTo(FSecs[5].Top + FAcc.ScrollY - 8);
  AssertEquals('setup: all of the gap', 8, FSecs[5].Top);
  AssertEquals('setup: and nothing above it', 0, FSecs[4].Top + FSecs[4].Height);
  ToDensity(144, 192);
  AssertEquals('all of it again', 10, FSecs[5].Top);
  AssertEquals('and nothing above it', 0, FSecs[4].Top + FSecs[4].Height);
end;

procedure TAccordionScrollTest.AlsoWithItsLastPixelInView;
begin
  ALongStack;
  ToDensity(96, 192);
  FAcc.ScrollTo(FSecs[5].Top + FSecs[5].Height - 1 + FAcc.ScrollY);
  AssertEquals('setup', 1, FSecs[5].Top + FSecs[5].Height);
  ToDensity(192, 96);
  AssertEquals('half a pixel is one too', 1, FSecs[5].Top + FSecs[5].Height);
end;

{ Taken off, and the stack not laid out since: LCL waits for a form that shows. }
procedure TAccordionScrollTest.AndWithoutThatSectionAboutTheSamePlace;
var
  was: Integer;
begin
  ALongStack;
  FAcc.ScrollTo(FSecs[5].Top + FAcc.ScrollY);
  was := FAcc.ScrollY;
  FSecs[5].Free;
  FSecs[5] := FSecs[6];
  ToDensity(96, 144);
  AssertTrue(Format('%d at 96 is %d at 144', [was, FAcc.ScrollY]),
    Abs(FAcc.ScrollY - 1.5 * was) <= 1);
end;

procedure TAccordionScrollTest.TheEndStaysTheEnd;
var
  was, top: Integer;
begin
  ALongStack;
  FAcc.ScrollTo(MaxInt);
  was := FAcc.ScrollY;
  top := AtTheTop;
  AssertEquals('setup: at the end', 300, FSecs[11].Top + FSecs[11].Height);
  ToDensity(96, 144);
  AssertEquals('at the end of the new range', FAcc.ScrollMax, FAcc.ScrollY);
  AssertEquals('the last section ends at the bottom', 450, FSecs[11].Top + FSecs[11].Height);
  AssertEquals('the same section at the top', top, AtTheTop);
  ToDensity(144, 96);
  AssertEquals('and back', was, FAcc.ScrollY);
end;

{ The heights are rounded, and where a pixel or two of a section are left at the top, the new end is
  now and then past them. }
procedure TAccordionScrollTest.TheSectionAtTheTopGoesBeforeTheEnd;
var
  h, top, short: Integer;
begin
  ALongStack;
  short := 0;
  for h := 200 to 320 do
  begin
    FAcc.Height := h;
    FAcc.Lay;
    FAcc.ScrollTo(MaxInt);
    top := AtTheTop;
    ToDensity(96, 144);
    if FAcc.ScrollY < FAcc.ScrollMax then
    begin
      Inc(short);
      AssertTrue(Format('%d: all but a few pixels of the end (%d of %d)',
        [h, FAcc.ScrollY, FAcc.ScrollMax]), FAcc.ScrollMax - FAcc.ScrollY <= 8);
      AssertEquals(Format('%d: the same section', [h]), top, AtTheTop);
    end
    else if AtTheTop <> top then
      { the end is the end: a pixel or two of the one before come into view }
      AssertTrue(Format('%d: %d px of another section', [h, FSecs[top].Top]),
        (AtTheTop < top) and (FSecs[top].Top <= 8 + 11));
    ToDensity(144, 96);
  end;
  AssertTrue('setup: it happens', short > 0);
end;

procedure TAccordionScrollTest.AnAnimationGoesOnWhereItWas;
var
  i: Integer;
  tops, bottoms: array[0..11] of Integer;
begin
  ALongStack;
  FAcc.Animates := True;
  FAcc.ScrollTo(FSecs[4].Top + FAcc.ScrollY);
  FSecs[6].AnimationDuration := 200;
  FSecs[6].Collapsed := True;
  FAcc.Step(40);
  AssertTrue('setup: on its way', FAcc.Animating);
  AssertTrue('setup: neither open nor closed', (FSecs[6].Height > 21) and (FSecs[6].Height < 82));
  for i := 0 to High(FSecs) do
  begin
    tops[i] := FSecs[i].Top;
    bottoms[i] := FSecs[i].Top + FSecs[i].Height;
  end;
  ToDensity(96, 144);
  AssertTrue('still on its way', FAcc.Animating);
  for i := 4 to High(FSecs) do
  begin
    { every height and gap above it is rounded for itself }
    AssertTrue(Format('section %d where it was: %d, now %d', [i, tops[i], FSecs[i].Top]),
      Abs(FSecs[i].Top - 1.5 * tops[i]) <= i - 2);
    AssertTrue(Format('section %d as high: %d, now %d', [i, bottoms[i] - tops[i],
      FSecs[i].Height]), Abs(FSecs[i].Height - 1.5 * (bottoms[i] - tops[i])) <= 2);
  end;
  AssertEquals('the same section at the top', 0, FSecs[4].Top);
  FAcc.Step(1000);
  AssertFalse('setup: it is over', FAcc.Animating);
  AssertEquals('and still', 0, FSecs[4].Top);
  AssertEquals('setup: closed', FSecs[6].HeaderHeightPx, FSecs[6].Height);
  ToDensity(144, 96);
  AssertEquals('and back', 0, FSecs[4].Top);
end;

procedure TAccordionScrollTest.OnTheOtherMonitorAnAnimationStartsWhereItIs;
var
  i, bottom: Integer;
  tops: array[0..11] of Integer;
begin
  ALongStack;
  FAcc.ScrollTo(FSecs[4].Top + FAcc.ScrollY);
  ToDensity(96, 144);
  FAcc.Animates := True;
  FSecs[6].AnimationDuration := 200;
  for i := 0 to High(FSecs) do tops[i] := FSecs[i].Top;
  bottom := FSecs[6].Top + FSecs[6].Height;
  FSecs[6].Collapsed := True;
  AssertTrue('setup: it has just started', FAcc.Animating);
  for i := 0 to High(FSecs) do
    AssertEquals(Format('section %d', [i]), tops[i], FSecs[i].Top);
  AssertEquals('as high as it was', bottom, FSecs[6].Top + FSecs[6].Height);
end;

procedure TAccordionScrollTest.AStackThatFitsThereStartsAtTheTopAgain;
begin
  Sections(3);   // 360 in 300
  FAcc.ScrollTo(50);
  FAcc.Align := alClient;
  FAcc.MinBodyHeight := 40;   // 180
  AssertEquals('setup: it fits', 0, FAcc.ScrollMax);
  ToDensity(96, 144);
  AssertEquals('nothing to scroll', 0, FAcc.ScrollY);
  AssertEquals('from the top', 0, FSecs[0].Top);
end;

{ Without a range the offset is at its end as well as at its start. }
procedure TAccordionScrollTest.AStackThatFittedHereStartsAtTheTop;
var
  i: Integer;
begin
  Sections(3);
  FAcc.ScrollTo(10);
  FAcc.ScrollTo(0);
  for i := 0 to 2 do FSecs[i].HeaderHeight := 22;
  FAcc.MinBodyHeight := 62;
  FAcc.Height := 252;
  FAcc.Lay;
  AssertEquals('setup: it fits to the pixel', 0, FAcc.ScrollMax);
  ToDensity(96, 120);
  AssertEquals('setup: 28 and 78, three times, in 315', 3, FAcc.ScrollMax);
  AssertEquals('at the top', 0, FAcc.ScrollY);
end;

procedure TAccordionScrollTest.ShowForm;
begin
  FForm.Position := poDesigned;
  FForm.BorderStyle := bsNone;
  FForm.SetBounds(-6000, -6000, 400, 300);
  FForm.Visible := True;
  Application.ProcessMessages;
end;

function TAccordionScrollTest.Place: string;
begin
  Result := Format('%d, section %d at %d', [FAcc.ScrollY, AtTheTop, FSecs[AtTheTop].Top]);
end;

{ LCL does not scale the height of an aligned control: it gets one when the form is laid out after the
  pass. On the way down the stack is laid out in the height of the denser monitor first, which has
  room for more of it, and the offset was cut down to that. }
procedure TAccordionScrollTest.AnAlignedStackKeepsItsPlaceToo;
const
  CDensities: array[0..1] of Integer = (144, 192);
var
  i, own, d, k: Integer;
  was, s: string;
  top: Integer;
begin
  ALongStack;
  ShowForm;
  for i := 0 to 4 do
    for own := 0 to 1 do
    begin
      FAcc.ParentFont := own = 0;
      if own = 1 then FAcc.Font.Italic := True;
      FAcc.Align := alNone;
      FAcc.Anchors := [akLeft, akTop];
      FAcc.SetBounds(0, 0, 200, 300);
      case i of
        1: FAcc.Align := alClient;
        2: FAcc.Align := alLeft;
        3: FAcc.Align := alRight;
        4: FAcc.Anchors := [akLeft, akTop, akRight, akBottom];
      end;
      Application.ProcessMessages;
      AssertTrue('setup: a long way to scroll', FAcc.ScrollMax > 300);
      d := CDensities[(i + own) mod 2];
      for k := 1 to 7 do
      begin
        FAcc.ScrollTo(FAcc.ScrollMax * k div 7);
        was := Place;
        top := AtTheTop;
        s := Format('case %d, a font of its own %d, by way of %d, from %s: ', [i, own, d, was]);
        ToDensity(96, d);
        Application.ProcessMessages;
        AssertEquals(s + 'the same section there', top, AtTheTop);
        ToDensity(d, 96);
        Application.ProcessMessages;
        AssertEquals(s + 'and back', was, Place);
      end;
    end;
end;

{ A page is laid out when it shows. It may have been on several monitors by then. }
procedure TAccordionScrollTest.AlsoOnAPageThatDoesNotShow;
var
  pages: TPageControl;
  k: Integer;
  was: string;
begin
  ALongStack;
  pages := TPageControl.Create(FForm);
  pages.Align := alClient;
  pages.Parent := FForm;
  pages.AddTabSheet;
  pages.AddTabSheet;
  FAcc.Parent := pages.Pages[0];
  FAcc.Align := alClient;
  pages.ActivePageIndex := 0;
  ShowForm;
  for k := 1 to 7 do
  begin
    FAcc.ScrollTo(FAcc.ScrollMax * k div 7);
    was := Place;
    pages.ActivePageIndex := 1;
    Application.ProcessMessages;
    ToDensity(96, 192);
    ToDensity(192, 120);
    ToDensity(120, 96);
    pages.ActivePageIndex := 0;
    Application.ProcessMessages;
    AssertEquals('after three of them', was, Place);
  end;
end;

procedure TAccordionScrollTest.AndOnAFormThatWasHidden;
const
  CAligns: array[0..1] of TAlign = (alClient, alLeft);   // LCL scales the width of the second
var
  i, k: Integer;
  was: string;
begin
  ALongStack;
  ShowForm;
  for i := 0 to High(CAligns) do
  begin
    FAcc.Align := CAligns[i];
    Application.ProcessMessages;
    for k := 1 to 7 do
    begin
      FAcc.ScrollTo(FAcc.ScrollMax * k div 7);
      was := Place;
      ToDensity(96, 192);
      Application.ProcessMessages;
      FForm.Visible := False;
      Application.ProcessMessages;
      ToDensity(192, 96);
      Application.ProcessMessages;
      FForm.Visible := True;
      Application.ProcessMessages;
      AssertEquals(Format('case %d, shown again', [i]), was, Place);
    end;
  end;
end;

{ What is kept is kept for a place nobody has left. }
procedure TAccordionScrollTest.ScrolledSinceItStaysThere;
var
  h: Integer;
begin
  ALongStack;
  FAcc.ScrollTo(FAcc.ScrollMax);
  ToDensity(96, 144);
  FAcc.ScrollTo(75);
  AssertEquals('setup', 75, FAcc.ScrollY);
  FAcc.Lay;
  AssertEquals('laid out again', 75, FAcc.ScrollY);
  AssertEquals('setup', 0, AtTheTop);
  h := FSecs[0].Height;
  ToDensity(144, 192);
  AssertEquals('and on the next monitor', MulDiv(75, FSecs[0].Height, h), FAcc.ScrollY);
end;

procedure TAccordionScrollTest.FreedRightAfterwardsNothingComesBack;
begin
  ALongStack;
  ShowForm;
  FAcc.ScrollTo(100);
  ToDensity(96, 144);
  FreeAndNil(FAcc);
  Application.ProcessMessages;   // what it had asked for later must not reach it
  AssertTrue('the form goes on', FForm.Visible);
end;

{ Once the form is laid out, the change of the monitor is over: a higher window cuts the offset down,
  and a lower one does not bring it back -- as it is without any. }
procedure TAccordionScrollTest.AfterwardsAWindowIsJustAWindow;
var
  high, i: Integer;
begin
  ALongStack;
  FAcc.Align := alClient;
  ShowForm;
  for i := 1 to 2 do
  begin
    FAcc.ScrollTo(FAcc.ScrollMax);
    ToDensity(96, 144);
    Application.ProcessMessages;
    AssertEquals('setup: at the end', FAcc.ScrollMax, FAcc.ScrollY);
    FForm.Height := FForm.Height + 200;
    Application.ProcessMessages;
    high := FAcc.ScrollMax;
    AssertEquals('the end is nearer', high, FAcc.ScrollY);
    FForm.Height := FForm.Height - 200;
    Application.ProcessMessages;
    AssertEquals('setup: and as far as before', high + 200, FAcc.ScrollMax);
    AssertEquals('it stays where it is', high, FAcc.ScrollY);
    ToDensity(144, 96);
    Application.ProcessMessages;
  end;
end;

{ Put on another form, it takes that form's font, and nothing else is scaled. }
procedure TAccordionScrollTest.OnADenserFormItKeepsItsPlaceToo;
var
  other: TForm;
  was: string;
begin
  ALongStack;
  FAcc.ScrollTo(FSecs[5].Top + FAcc.ScrollY);
  was := Place;
  other := TForm.CreateNew(nil);
  try
    other.Font.PixelsPerInch := 192;
    FAcc.Parent := other;
    AssertEquals('setup: its font', 192, FAcc.Font.PixelsPerInch);
    FAcc.Lay;
    AssertEquals('the same section', 5, AtTheTop);
    AssertEquals('at its very top', 0, FSecs[5].Top);
    FAcc.Parent := FForm;
    FAcc.Lay;
    AssertEquals('and back', was, Place);
  finally
    if FAcc.Parent <> FForm then FAcc.Parent := FForm;
    other.Free;
  end;
end;

initialization
  RegisterTest(TAccordionScrollTest);
end.
