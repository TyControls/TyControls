unit test.memo.linesadd;
{$mode objfpc}{$H+}
{ TTyMemo.Lines is handed out bare, so a mutation THROUGH it -- Lines.Add, Lines.Delete,
  Lines[i] := ... -- never reaches the control. Only the Lines SETTER invalidates.

  It looks like it works, which is what makes it expensive: the visual-row cache starts invalid,
  so lines added while the form is being built render fine. It breaks on the append that happens
  AFTER the memo has painted once -- the running-log pattern, which two shipped demos use on
  real TTyMemo instances (examples/classic/dialogs, examples/classic/filedialog).

  TTyComboBox hooks its own list one line into its constructor (FItems.OnChange := @ItemsChanged),
  which is what makes this an oversight rather than a design position.

  #622: and once it reached the control, every append laid out and measured every line again,
  so a running log got slower the longer it ran. Lines added at the end and lines removed from
  the start now keep what was worked out about the others; the differential test below checks
  after every step of long random sequences that what is kept equals a build from scratch. }
interface
uses
  Classes, SysUtils, Types, Graphics, Forms, StdCtrls, fpcunit, testregistry,
  tyControls.Types, tyControls.ScrollBar, tyControls.Memo;
type
  TMemoLinesProbe = class(TTyMemo)
  public
    { Force the state a painted memo is in: the visual rows built and marked valid. }
    procedure ProbeEnsureRows(APPI: Integer);
    function ProbeRowCount: Integer;
    { #622: what a paint and the scroll bars ask for: the rows and the widest line. }
    procedure ProbePaintState;
    function ProbeRows: TTyVisualRowArray;
    function ProbeWidest: Integer;
    function ProbeMaxTop: Integer;
    function ProbeBar(AKind: TTyScrollBarKind): TTyScrollBar;
    function RowLinesBuilt: Integer;
    function LineEstimates: Integer;
    function LineMeasures: Integer;
    function PrefixMeasures: Integer;
    function ChangesKept: Integer;
    function WrapsKeptLines: Integer;
    function WrapsKeptWidths: Integer;
    function WidestSearches: Integer;
    function WidestMeasured: Integer;
  end;

  TMemoLinesAddTest = class(TTestCase)
  private
    FChanges: Integer;
    procedure CountChange(Sender: TObject);
    function NewMemo(AWrap: Boolean; ALines: Integer): TMemoLinesProbe;
    procedure CheckSame(const AStep: string; M: TMemoLinesProbe);
    procedure RunDifferential(AWrap: Boolean; ASeed: Cardinal; ASteps: Integer;
      AWidth: Integer = 400);
  published
    procedure AddAfterFirstPaintIsSeen;
    procedure DeleteAfterFirstPaintIsSeen;
    procedure AssigningLinesStillWorks;
    { #622 }
    procedure AppendLaysOutAndMeasuresOnlyTheNewLines;
    procedure AppendOutsideABatchLaysOutOnlyTheNewLines;
    procedure AppendThroughEveryRouteIsKept;
    procedure AppendOfShortLinesMeasuresNone;
    procedure APaintInTheMiddleOfABatchSearchesNothing;
    procedure ASearchInTheMiddleOfABatchSeesItsLines;
    procedure WidestAfterABatchLaidOutAgainInTheMiddle;
    procedure FrontDeleteLaysOutAndMeasuresNothing;
    procedure FrontDeleteOfTheWidestLineFindsTheNextWidest;
    procedure WrappedAppendLaysOutOnlyTheNewLines;
    procedure WrappedFrontDeleteLaysOutNothing;
    procedure WrappedAppendWithNoRoomToWrap;
    procedure WrappedLogKeepsItsWidthsBounded;
    procedure ALineRepeatedCountsOnceAgainstTheKeptWidths;
    procedure MiddleEditLooksAtTheChangedLine;
    { #698 }
    procedure AResizeWithoutWordWrapWorksOutNothing;
    procedure AResizeWithWordWrapWrapsAgain;
    procedure TheRangeFollowsTheWidthOfTheMemo;
    procedure ANewFontMeasuresAgainWithoutAResize;
    procedure LinesDroppedByCapacityAreGoneAfterAResize;
    procedure AppendAfterAssigningTheLinesIsKept;
    procedure AppendAfterTheFontChangedIsLaidOutAgain;
    procedure WrappedLogKeepsItsWrapsBounded;
    procedure AppendKeepsTheObservableBehaviour;
    procedure DifferentialNoWrap;
    procedure DifferentialNoWrapSecondSeed;
    procedure DifferentialWrap;
    procedure DifferentialWrapSecondSeed;
    procedure DifferentialWrapNoRoom;
  end;

implementation

const
  LongWord = 'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor ';

procedure TMemoLinesProbe.ProbeEnsureRows(APPI: Integer);
begin
  EnsureVisualRows(APPI);
end;

function TMemoLinesProbe.ProbeRowCount: Integer;
begin
  { Goes THROUGH the cache -- which is the point: a mutation the control never heard about
    leaves EnsureVisualRows short-circuiting on a stale FVisualRowsValid. }
  Result := TotalVisualRows(96);
end;

procedure TMemoLinesProbe.ProbePaintState;
begin
  EnsureVisualRows(Font.PixelsPerInch);
  WidestLineWidth(Font.PixelsPerInch);
end;

function TMemoLinesProbe.ProbeRows: TTyVisualRowArray;
begin
  EnsureVisualRows(Font.PixelsPerInch);
  { The cache itself, since EnsureVisualRows just made it current for this width. }
  Result := Copy(RowsFor(ContentWidthFor(Font.PixelsPerInch), Font.PixelsPerInch));
end;

function TMemoLinesProbe.ProbeWidest: Integer;
begin
  Result := WidestLineWidth(Font.PixelsPerInch);
end;

function TMemoLinesProbe.ProbeMaxTop: Integer;
begin
  Result := MaxTopLine;
end;

function TMemoLinesProbe.ProbeBar(AKind: TTyScrollBarKind): TTyScrollBar;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TTyScrollBar) and (TTyScrollBar(Controls[i]).Kind = AKind) then
      Exit(TTyScrollBar(Controls[i]));
end;

function TMemoLinesProbe.RowLinesBuilt: Integer;
begin
  Result := FRowLinesBuilt;
end;

function TMemoLinesProbe.LineEstimates: Integer;
begin
  Result := FLineEstimates;
end;

function TMemoLinesProbe.LineMeasures: Integer;
begin
  Result := FLineTotalMeasures;
end;

function TMemoLinesProbe.PrefixMeasures: Integer;
begin
  Result := FPrefixMeasures;
end;

function TMemoLinesProbe.ChangesKept: Integer;
begin
  Result := FLinesChangesKept;
end;

function TMemoLinesProbe.WrapsKeptLines: Integer;
var
  widths: Integer;
begin
  WrapsKept(Result, widths);
end;

function TMemoLinesProbe.WrapsKeptWidths: Integer;
var
  lineCount: Integer;
begin
  WrapsKept(lineCount, Result);
end;

function TMemoLinesProbe.WidestSearches: Integer;
begin
  Result := FWidestSearches;
end;

function TMemoLinesProbe.WidestMeasured: Integer;
begin
  Result := FWidestMeasured;
end;

{ A line no other test line has, so its width cannot come out of a cache by its text. }
function LogLine(N: Integer): string;
begin
  Result := Format('%.6d 2026-12-20 12:34:56 [info] worker %d handled request %d',
    [N, N mod 7, N * 13]);
end;

procedure TMemoLinesAddTest.CountChange(Sender: TObject);
begin
  Inc(FChanges);
end;

function TMemoLinesAddTest.NewMemo(AWrap: Boolean; ALines: Integer): TMemoLinesProbe;
var
  i: Integer;
begin
  Result := TMemoLinesProbe.Create(nil);
  Result.SetBounds(0, 0, 1000, 300);
  Result.ScrollBars := ssAutoBoth;
  Result.WordWrap := AWrap;
  Result.Lines.BeginUpdate;
  for i := 1 to ALines do Result.Lines.Add(LogLine(i));
  Result.Lines.EndUpdate;
  Result.ProbePaintState;   // the memo has painted
end;

procedure TMemoLinesAddTest.AddAfterFirstPaintIsSeen;
var m: TMemoLinesProbe;
begin
  m := TMemoLinesProbe.Create(nil);
  try
    m.SetBounds(0, 0, 200, 100);
    m.Lines.Text := 'one';
    m.ProbeEnsureRows(96);                 // the memo has now "painted"
    AssertEquals('one line to start', 1, m.ProbeRowCount);
    m.Lines.Add('two');                    // the running-log pattern
    AssertEquals('the appended line is part of the content', 2, m.ProbeRowCount);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.DeleteAfterFirstPaintIsSeen;
var m: TMemoLinesProbe;
begin
  m := TMemoLinesProbe.Create(nil);
  try
    m.SetBounds(0, 0, 200, 100);
    m.Lines.Text := 'one' + LineEnding + 'two';
    m.ProbeEnsureRows(96);
    AssertEquals('two lines to start', 2, m.ProbeRowCount);
    m.Lines.Delete(1);
    AssertEquals('the removed line is gone from the content', 1, m.ProbeRowCount);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AssigningLinesStillWorks;
var m: TMemoLinesProbe;
begin
  { The setter path already invalidated; hooking the list must not break it, and must not
    double-invalidate its way into a loop. }
  m := TMemoLinesProbe.Create(nil);
  try
    m.SetBounds(0, 0, 200, 100);
    m.Lines.Text := 'a';
    m.ProbeEnsureRows(96);
    m.Lines.Text := 'a' + LineEnding + 'b' + LineEnding + 'c';
    AssertEquals('assignment is still seen', 3, m.ProbeRowCount);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AppendLaysOutAndMeasuresOnlyTheNewLines;
var
  m: TMemoLinesProbe;
  i, rows0, est0, meas0: Integer;
begin
  m := NewMemo(False, 3000);
  try
    rows0 := m.RowLinesBuilt;
    est0 := m.LineEstimates;
    meas0 := m.LineMeasures;
    m.Lines.BeginUpdate;
    for i := 1 to 5 do m.Lines.Add(LogLine(10000 + i));
    m.Lines.EndUpdate;
    m.ProbePaintState;
    AssertEquals('the rows are there', 3005, Length(m.ProbeRows));
    AssertTrue('rows laid out for the 5 new lines only, not ' + IntToStr(m.RowLinesBuilt - rows0),
      m.RowLinesBuilt - rows0 <= 5);
    AssertTrue('widths estimated for the 5 new lines only, not ' + IntToStr(m.LineEstimates - est0),
      m.LineEstimates - est0 <= 5);
    AssertTrue('whole lines measured: the 5 new ones at most, not ' + IntToStr(m.LineMeasures - meas0),
      m.LineMeasures - meas0 <= 5);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AppendOutsideABatchLaysOutOnlyTheNewLines;
var
  m: TMemoLinesProbe;
  i, rows0, est0: Integer;
begin
  m := NewMemo(False, 3000);
  try
    rows0 := m.RowLinesBuilt;
    est0 := m.LineEstimates;
    for i := 1 to 5 do
    begin
      m.Lines.Add(LogLine(10000 + i));
      m.ProbePaintState;
    end;
    AssertTrue('rows laid out for the 5 new lines only, not ' + IntToStr(m.RowLinesBuilt - rows0),
      m.RowLinesBuilt - rows0 <= 5);
    AssertTrue('widths estimated for the 5 new lines only, not ' + IntToStr(m.LineEstimates - est0),
      m.LineEstimates - est0 <= 5);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AppendThroughEveryRouteIsKept;
var
  m: TMemoLinesProbe;
  more: TStringList;
  rows0, est0: Integer;
begin
  m := NewMemo(False, 3000);
  more := TStringList.Create;
  try
    more.Add(LogLine(20001));
    more.Add(LogLine(20002));
    rows0 := m.RowLinesBuilt;
    est0 := m.LineEstimates;
    m.Lines.Append(LogLine(20000));
    m.ProbePaintState;
    m.Lines.AddStrings(more);
    m.ProbePaintState;
    m.Lines.Insert(m.Lines.Count, LogLine(20003));
    m.ProbePaintState;
    m.Lines.AddObject(LogLine(20004), nil);
    m.ProbePaintState;
    AssertEquals('all five are there', 3005, Length(m.ProbeRows));
    AssertTrue('rows laid out for the 5 new lines only, not ' + IntToStr(m.RowLinesBuilt - rows0),
      m.RowLinesBuilt - rows0 <= 5);
    AssertTrue('widths estimated for the 5 new lines only, not ' + IntToStr(m.LineEstimates - est0),
      m.LineEstimates - est0 <= 5);
  finally
    more.Free;
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AppendOfShortLinesMeasuresNone;
var
  m: TMemoLinesProbe;
  i, wm0, w0: Integer;
begin
  m := NewMemo(False, 3000);
  try
    w0 := m.ProbeWidest;
    wm0 := m.WidestMeasured;
    for i := 1 to 5 do
    begin
      m.Lines.Add('ok');
      m.ProbePaintState;
    end;
    AssertEquals('a line far too short to be the widest is not measured', 0, m.WidestMeasured - wm0);
    AssertEquals('and the widest stays', w0, m.ProbeWidest);
    m.Lines.Add(LogLine(1) + LongWord);
    AssertTrue('a wider one is', m.ProbeWidest > w0);
    AssertEquals('measuring it alone', 1, m.WidestMeasured - wm0);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.APaintInTheMiddleOfABatchSearchesNothing;
var
  m: TMemoLinesProbe;
  i, search0, est0: Integer;
begin
  { Until the batch ends nobody has been told the lines changed: the widest line found before
    it stands, as it always did, instead of a search over every line at each paint. }
  m := NewMemo(False, 3000);
  try
    search0 := m.WidestSearches;
    est0 := m.LineEstimates;
    m.Lines.BeginUpdate;
    for i := 1 to 5 do
    begin
      m.Lines.Add(LogLine(9000 + i));
      m.ProbePaintState;
    end;
    AssertEquals('no search while the batch is open', 0, m.WidestSearches - search0);
    m.Lines.EndUpdate;
    m.ProbePaintState;
    AssertEquals('nor after it', 0, m.WidestSearches - search0);
    AssertTrue('the 5 lines estimated, not ' + IntToStr(m.LineEstimates - est0),
      m.LineEstimates - est0 <= 5);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.ASearchInTheMiddleOfABatchSeesItsLines;
var
  m, ref: TMemoLinesProbe;
begin
  { With WordWrap nothing asks for the widest line after a change, so after the widest line is
    deleted from the start the width is left to be searched for. A search in the middle of the
    next batch goes over the lines as they are then, not as they were. }
  m := NewMemo(True, 50);
  ref := TMemoLinesProbe.Create(nil);
  try
    { Only just the widest, so that the search measured every line (and knows its width). }
    m.Lines[0] := m.Lines[0] + ' w';
    m.ProbePaintState;
    m.Lines.Delete(0);
    m.Lines.BeginUpdate;
    m.Lines[10] := m.Lines[10] + LongWord + LongWord;
    ref.SetBounds(0, 0, m.Width, m.Height);
    ref.Lines.Assign(m.Lines);
    AssertEquals('the widest line of the lines as they are', ref.ProbeWidest, m.ProbeWidest);
    m.Lines.EndUpdate;
  finally
    ref.Free;
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.WidestAfterABatchLaidOutAgainInTheMiddle;
var
  m: TMemoLinesProbe;
  i: Integer;
begin
  { Turning WordWrap over in the middle of a batch works the widths out for the lines as they are
    then (a resize did, before #698); the batch's account is of the lines before it, so what was
    found is not what it applies to. Each line narrower than the one before, so a width taken for another line shows. }
  m := TMemoLinesProbe.Create(nil);
  try
    m.SetBounds(0, 0, 400, 200);
    m.ScrollBars := ssAutoBoth;
    for i := 0 to 9 do m.Lines.Add(StringOfChar('W', 100 - 5 * i));
    m.ProbePaintState;
    m.Lines.BeginUpdate;
    m.Lines.Delete(0);
    m.Lines.Delete(0);
    m.WordWrap := True;
    m.WordWrap := False;
    m.Lines.Add('x');
    m.Lines.EndUpdate;
    CheckSame('after the batch', m);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.FrontDeleteLaysOutAndMeasuresNothing;
var
  m: TMemoLinesProbe;
  i, rows0, est0, meas0, search0, wm0: Integer;
begin
  m := NewMemo(False, 3000);
  try
    m.Lines[1500] := m.Lines[1500] + ' and the widest line, by far, is this one in the middle';
    m.ProbePaintState;
    rows0 := m.RowLinesBuilt;
    est0 := m.LineEstimates;
    meas0 := m.LineMeasures;
    search0 := m.WidestSearches;
    wm0 := m.WidestMeasured;
    for i := 1 to 5 do
    begin
      m.Lines.Delete(0);   // a log keeping to its maximum length
      m.ProbePaintState;
    end;
    AssertEquals('the rows are there', 2995, Length(m.ProbeRows));
    AssertEquals('the first row is the old sixth line', 0, m.ProbeRows[0].Line);
    AssertEquals('no line laid out again', 0, m.RowLinesBuilt - rows0);
    AssertEquals('no width estimated again', 0, m.LineEstimates - est0);
    AssertEquals('no line measured again', 0, m.LineMeasures - meas0);
    AssertEquals('the widest line was not deleted: no search for it', 0, m.WidestSearches - search0);
    AssertEquals('and no line measured for it', 0, m.WidestMeasured - wm0);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.FrontDeleteOfTheWidestLineFindsTheNextWidest;
var
  m, ref: TMemoLinesProbe;
  meas0, est0, search0, wm0: Integer;
begin
  m := NewMemo(False, 3000);
  ref := nil;
  try
    m.Lines[0] := m.Lines[0] + ' -- the widest line of all, at the very top of the log';
    m.Lines[2000] := m.Lines[2000] + ' -- the second widest';
    m.ProbePaintState;
    meas0 := m.LineMeasures;
    est0 := m.LineEstimates;
    search0 := m.WidestSearches;
    wm0 := m.WidestMeasured;
    m.Lines.Delete(0);
    ref := TMemoLinesProbe.Create(nil);
    ref.SetBounds(0, 0, 1000, 300);
    ref.ScrollBars := ssAutoBoth;
    ref.Lines.Assign(m.Lines);
    AssertEquals('the widest is the next widest line', ref.ProbeWidest, m.ProbeWidest);
    AssertEquals('it was searched for again', 1, m.WidestSearches - search0);
    AssertTrue('from what was known of the lines: measuring a few, not ' + IntToStr(m.WidestMeasured - wm0),
      m.WidestMeasured - wm0 <= 5);
    AssertTrue('and few whole-line measurements, not ' + IntToStr(m.LineMeasures - meas0),
      m.LineMeasures - meas0 <= 5);
    AssertEquals('estimating none of them again', 0, m.LineEstimates - est0);
  finally
    ref.Free;
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.WrappedAppendLaysOutOnlyTheNewLines;
var
  m: TMemoLinesProbe;
  i, rows0, pre0: Integer;
begin
  m := NewMemo(True, 3000);
  try
    rows0 := m.RowLinesBuilt;
    pre0 := m.PrefixMeasures;
    m.Lines.BeginUpdate;
    for i := 1 to 5 do m.Lines.Add(LogLine(10000 + i) + ' ' + LongWord + LongWord);
    m.Lines.EndUpdate;
    m.ProbePaintState;
    AssertTrue('rows laid out for the 5 new lines only, not ' + IntToStr(m.RowLinesBuilt - rows0),
      m.RowLinesBuilt - rows0 <= 5);
    AssertTrue('the new lines were wrapped', Length(m.ProbeRows) > 3005);
    AssertTrue('and measured', m.PrefixMeasures > pre0);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.WrappedFrontDeleteLaysOutNothing;
var
  m: TMemoLinesProbe;
  i, rows0: Integer;
begin
  m := NewMemo(True, 3000);
  try
    rows0 := m.RowLinesBuilt;
    for i := 1 to 5 do
    begin
      m.Lines.Delete(0);
      m.ProbePaintState;
    end;
    AssertEquals('no line laid out again', 0, m.RowLinesBuilt - rows0);
    AssertEquals('the rows are there', 2995, Length(m.ProbeRows));
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.WrappedAppendWithNoRoomToWrap;
var
  m: TMemoLinesProbe;
begin
  { Narrower than its padding the memo has no room to wrap in and a row is a whole line, while
    what the wraps knew of the lines is still that of the width before. }
  m := NewMemo(True, 30);
  try
    m.Width := 4;
    m.ProbePaintState;
    m.Lines.Add(LongWord);
    CheckSame('no room', m);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.ALineRepeatedCountsOnceAgainstTheKeptWidths;
var
  m: TMemoLinesProbe;
  i, kept, was: Integer;
  big: string;
begin
  { Lines with the same text share one wrap. Added one after another they count against the
    kept widths once, as a build counts them: counted each time, a log that repeats a line
    would use the allowance up with nothing kept, and the lines after it would be measured
    again on every hit test. }
  m := TMemoLinesProbe.Create(nil);
  try
    m.SetBounds(0, 0, 1000, 300);
    m.WordWrap := True;
    big := '';
    for i := 1 to 5 do big := big + LongWord;   // 400 characters
    { Enough lines for the scroll bar from the start: its coming would lay everything out. }
    m.Lines.BeginUpdate;
    for i := 1 to 60 do m.Lines.Add(big);
    m.Lines.EndUpdate;
    m.ProbePaintState;
    was := m.ChangesKept;
    m.Lines.BeginUpdate;
    for i := 1 to 2600 do m.Lines.Add(big);     // 2600 x 400 > the million, were each counted
    m.Lines.EndUpdate;
    m.ProbePaintState;
    AssertEquals('they were added to what was there', was + 1, m.ChangesKept);
    kept := m.WrapsKeptWidths;
    m.Lines.Add('another ' + big);
    m.ProbePaintState;
    AssertTrue('a new line still keeps its widths: ' + IntToStr(m.WrapsKeptWidths - kept),
      m.WrapsKeptWidths - kept >= 400);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.WrappedLogKeepsItsWidthsBounded;
var
  m: TMemoLinesProbe;
  i, kept: Integer;
  big: string;
begin
  { The wraps keep the widths of a million characters at most, like a build does (#592); the
    lines added after it keep where their rows end only. }
  m := TMemoLinesProbe.Create(nil);
  try
    m.SetBounds(0, 0, 1000, 300);
    m.WordWrap := True;
    big := '';
    for i := 1 to 5 do big := big + LongWord;   // 400 characters
    m.Lines.BeginUpdate;
    for i := 1 to 2600 do m.Lines.Add(IntToStr(i) + big);
    m.Lines.EndUpdate;
    m.ProbePaintState;
    kept := m.WrapsKeptWidths;
    AssertTrue('the build kept a million widths or so, not ' + IntToStr(kept), kept >= 1000000);
    for i := 1 to 3 do
    begin
      m.Lines.Add('new ' + IntToStr(i) + big);
      m.ProbePaintState;
    end;
    AssertTrue('and the lines added since keep none: ' + IntToStr(m.WrapsKeptWidths - kept),
      m.WrapsKeptWidths - kept <= 0);
    AssertTrue('they were kept', m.ChangesKept >= 3);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AResizeWithoutWordWrapWorksOutNothing;
var
  m: TMemoLinesProbe;
  rows0, est0, meas0, search0, i: Integer;
begin
  m := NewMemo(False, 2000);
  try
    m.ScrollBars := ssAutoBoth;
    m.ProbePaintState;
    rows0 := m.RowLinesBuilt;
    est0 := m.LineEstimates;
    meas0 := m.LineMeasures;
    search0 := m.WidestSearches;
    for i := 1 to 10 do
    begin
      m.SetBounds(0, 0, 1000 - 37 * i, 300 + 11 * i);
      m.ProbePaintState;
    end;
    AssertEquals('no line is laid out', 0, m.RowLinesBuilt - rows0);
    AssertEquals('nor estimated', 0, m.LineEstimates - est0);
    AssertEquals('nor measured', 0, m.LineMeasures - meas0);
    AssertEquals('nor searched for', 0, m.WidestSearches - search0);
    CheckSame('after ten sizes', m);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AResizeWithWordWrapWrapsAgain;
var
  m: TMemoLinesProbe;
  rows: Integer;
begin
  m := NewMemo(True, 100);
  try
    rows := m.ProbeRowCount;
    m.Width := 120;
    m.ProbePaintState;
    AssertTrue('more rows in a narrow memo', m.ProbeRowCount > rows);
    CheckSame('narrow', m);
    m.Width := 1000;
    m.ProbePaintState;
    AssertEquals('and as many as before in a wide one', rows, m.ProbeRowCount);
    CheckSame('wide again', m);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.TheRangeFollowsTheWidthOfTheMemo;
var
  m: TMemoLinesProbe;
  max0: Integer;
begin
  { what a resize does change: how far there is to scroll }
  m := TMemoLinesProbe.Create(nil);
  try
    m.SetBounds(0, 0, 300, 200);
    m.ScrollBars := ssAutoBoth;
    m.Lines.Add(StringOfChar('W', 100));
    m.Lines.Add('short');
    m.ProbePaintState;
    max0 := m.ProbeBar(sbHorizontal).Max;
    m.Width := 260;
    AssertEquals('40 px less room, 40 px more to scroll', max0 + 40, m.ProbeBar(sbHorizontal).Max);
    m.Width := 5000;
    AssertFalse('room for all of it', m.ProbeBar(sbHorizontal).Visible);
    CheckSame('wide', m);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.ANewFontMeasuresAgainWithoutAResize;
var
  m: TMemoLinesProbe;
  w0: Integer;
begin
  m := NewMemo(False, 50);
  try
    m.ScrollBars := ssAutoBoth;
    m.ProbePaintState;
    w0 := m.ProbeWidest;
    m.StyleOverride := 'font-size: 24px';
    m.ProbePaintState;
    AssertTrue('wider letters, a wider line', m.ProbeWidest > w0);
    m.Width := m.Width - 100;
    CheckSame('and a resize after it', m);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.LinesDroppedByCapacityAreGoneAfterAResize;
var
  m: TMemoLinesProbe;
begin
  { the one way lines go without the list saying so }
  m := NewMemo(False, 50);
  try
    TStringList(m.Lines).Capacity := 20;
    AssertEquals(20, m.Lines.Count);
    m.Width := m.Width - 10;
    m.ProbePaintState;
    AssertEquals('a row for each line there is', 20, m.ProbeRowCount);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.MiddleEditLooksAtTheChangedLine;
var
  m: TMemoLinesProbe;
  rows0, est0: Integer;
begin
  { #622 kept the other lines only for changes at the two ends; since #680 it is the same
    wherever the change is (test.memo.editcost has the rest of them, and compares what is kept
    with a new memo). A new width still starts over. }
  m := NewMemo(False, 300);
  try
    rows0 := m.RowLinesBuilt;
    est0 := m.LineEstimates;
    m.Lines.Insert(150, 'inserted');
    m.ProbePaintState;
    AssertEquals('an insert in the middle lays out the new line', 1, m.RowLinesBuilt - rows0);
    AssertEquals('and estimates it', 1, m.LineEstimates - est0);
    rows0 := m.RowLinesBuilt;
    est0 := m.LineEstimates;
    m.Lines.Delete(m.Lines.Count - 1);
    m.ProbePaintState;
    AssertEquals('a delete at the end lays out nothing', 0, m.RowLinesBuilt - rows0);
    AssertEquals('and estimates nothing', 0, m.LineEstimates - est0);
    AssertEquals('the rows are those of the lines', 300, Length(m.ProbeRows));
    est0 := m.LineEstimates;
    m.Width := m.Width + 10;
    m.ProbePaintState;
    AssertEquals('nor does a new width (#698)', 0, m.LineEstimates - est0);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AppendAfterAssigningTheLinesIsKept;
var
  m: TMemoLinesProbe;
  sl: TStringList;
  i, rows0: Integer;
begin
  { What the control's own rewrites of the lines leave behind is where the next append starts. }
  m := NewMemo(False, 10);
  sl := TStringList.Create;
  try
    for i := 1 to 2000 do sl.Add(LogLine(i));
    m.Lines := sl;
    m.ProbePaintState;
    rows0 := m.RowLinesBuilt;
    m.Lines.Add(LogLine(5000));
    m.ProbePaintState;
    AssertEquals('after Lines := one line laid out', 1, m.RowLinesBuilt - rows0);
    m.Text := sl.Text;
    m.ProbePaintState;
    rows0 := m.RowLinesBuilt;
    m.Lines.Add(LogLine(5001));
    m.ProbePaintState;
    AssertEquals('after Text := one line laid out', 1, m.RowLinesBuilt - rows0);
  finally
    sl.Free;
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AppendAfterTheFontChangedIsLaidOutAgain;
var
  m: TMemoLinesProbe;
  wrap: Boolean;
begin
  for wrap := False to True do
  begin
    m := NewMemo(wrap, 60);
    try
      m.Lines.Add(LongWord + LongWord + LongWord);
      m.ProbePaintState;
      m.Font.PixelsPerInch := 144;   // the widths are those of another font now
      m.Lines.Add(LongWord + LongWord);
      CheckSame('wrap ' + BoolToStr(wrap, True), m);
    finally
      m.Free;
    end;
  end;
end;

procedure TMemoLinesAddTest.WrappedLogKeepsItsWrapsBounded;
var
  m: TMemoLinesProbe;
  i: Integer;
begin
  { The wraps of lines deleted from the start are not let pile up: a log that runs for days
    keeps wraps for about the lines it shows, not for every line it ever had. }
  m := NewMemo(True, 100);
  try
    for i := 1 to 600 do
    begin
      m.Lines.Add(LogLine(100000 + i) + ' ' + LongWord + LongWord);
      m.Lines.Delete(0);
      m.ProbePaintState;
    end;
    AssertTrue('wraps kept for ' + IntToStr(m.WrapsKeptLines) + ' lines',
      m.WrapsKeptLines <= 2 * 100 + 64 + 64 + 1);
    AssertTrue('and the log was kept, not laid out again each time', m.ChangesKept > 1000);
  finally
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.AppendKeepsTheObservableBehaviour;
var
  m: TMemoLinesProbe;
  i: Integer;
begin
  m := NewMemo(False, 50);
  try
    m.OnChange := @CountChange;
    m.SetCaret(40, 3);
    m.SelLength := 5;
    AssertTrue('a selection to start with', m.SelLength > 0);
    FChanges := 0;
    m.Lines.BeginUpdate;
    for i := 1 to 5 do m.Lines.Add(LogLine(500 + i));
    m.Lines.EndUpdate;
    AssertEquals('one OnChange for the batch (#110)', 1, FChanges);
    AssertEquals('a change by code drops the selection (#137)', 0, m.SelLength);
    AssertFalse('a change by code leaves Modified alone', m.Modified);
    AssertFalse('a change by code is no undo step', m.CanUndo);
    m.SetCaret(54, 70);
    FChanges := 0;
    for i := 1 to 3 do m.Lines.Delete(0);
    AssertEquals('one OnChange per delete', 3, FChanges);
    AssertEquals('the caret line is clamped to the last line', 51, m.CaretLine);
    AssertEquals('the caret column to its line', Length(m.Lines[51]), m.CaretCol);
    AssertEquals('the scroll range follows the rows', 52 - m.VisibleRows, m.ProbeMaxTop);
  finally
    m.Free;
  end;
end;

{ ---- Differential test ---- }

type
  TRng = record
    S: Cardinal;
  end;

function Next(var R: TRng; N: Integer): Integer;
begin
  {$push}{$Q-}{$R-}
  R.S := R.S * 1103515245 + 12345;
  {$pop}
  Result := Integer((R.S shr 8) mod Cardinal(N));
end;

function RandomLine(var R: TRng): string;
var
  i, n: Integer;
begin
  case Next(R, 12) of
    0: Result := '';
    1: Result := 'short';
    2: begin   // very long
         Result := '';
         n := 3 + Next(R, 5);
         for i := 1 to n do Result := Result + LongWord;
       end;
    3: Result := '中文测试，一行中文' + IntToStr(Next(R, 1000));
    4: Result := 'tab' + #9 + 'separated' + #9 + IntToStr(Next(R, 100));
    5: Result := 'mixed 中文 and ASCII ' + IntToStr(Next(R, 100000));
    6: Result := 'e' + #$CC#$81 + ' combining mark ' + IntToStr(Next(R, 10));
    7: Result := StringOfChar('W', 1 + Next(R, 80));
    8: Result := StringOfChar('i', 1 + Next(R, 120));
  else
    Result := LogLine(Next(R, 1000000));
  end;
end;

procedure TMemoLinesAddTest.CheckSame(const AStep: string; M: TMemoLinesProbe);
var
  ref: TMemoLinesProbe;
  a, b: TTyVisualRowArray;
  i: Integer;
  mb, rb: TTyScrollBar;
  k: TTyScrollBarKind;
begin
  a := M.ProbeRows;
  ref := TMemoLinesProbe.Create(nil);
  try
    ref.SetBounds(0, 0, M.Width, M.Height);
    ref.Font.PixelsPerInch := M.Font.PixelsPerInch;
    ref.ScrollBars := M.ScrollBars;
    ref.WordWrap := M.WordWrap;
    ref.StyleOverride := M.StyleOverride;
    ref.Lines.Assign(M.Lines);
    b := ref.ProbeRows;
    AssertEquals(AStep + ': row count', Length(b), Length(a));
    for i := 0 to High(a) do
      if (a[i].Line <> b[i].Line) or (a[i].StartCol <> b[i].StartCol)
        or (a[i].EndCol <> b[i].EndCol) then
        Fail(Format('%s: row %d is (%d,%d,%d), built from scratch (%d,%d,%d)',
          [AStep, i, a[i].Line, a[i].StartCol, a[i].EndCol, b[i].Line, b[i].StartCol, b[i].EndCol]));
    AssertEquals(AStep + ': widest line', ref.ProbeWidest, M.ProbeWidest);
    AssertEquals(AStep + ': MaxTopLine', ref.ProbeMaxTop, M.ProbeMaxTop);
    for k := sbHorizontal to sbVertical do
    begin
      mb := M.ProbeBar(k);
      rb := ref.ProbeBar(k);
      AssertEquals(AStep + ': bar visible', (rb <> nil) and rb.Visible, (mb <> nil) and mb.Visible);
      if (rb <> nil) and rb.Visible then
      begin
        AssertEquals(AStep + ': bar max', rb.Max, mb.Max);
        AssertEquals(AStep + ': bar page', rb.PageSize, mb.PageSize);
      end;
    end;
  finally
    ref.Free;
  end;
end;

procedure TMemoLinesAddTest.RunDifferential(AWrap: Boolean; ASeed: Cardinal; ASteps: Integer;
  AWidth: Integer);
var
  m: TMemoLinesProbe;
  R: TRng;
  step, i, n, op, kept0: Integer;
  more: TStringList;
  desc: string;

  procedure FrontDeleteMaybe;
  begin
    if m.Lines.Count > 0 then m.Lines.Delete(0);
  end;

begin
  R.S := ASeed;
  m := TMemoLinesProbe.Create(nil);
  more := TStringList.Create;
  try
    m.SetBounds(0, 0, AWidth, 200);
    m.ScrollBars := ssAutoBoth;
    m.WordWrap := AWrap;
    for i := 1 to 40 do m.Lines.Add(RandomLine(R));
    m.ProbePaintState;
    kept0 := m.ChangesKept;
    for step := 1 to ASteps do
    begin
      op := Next(R, 100);
      { Keep the document between a handful and some hundred lines, so front deletes and the
        empty document both come round. }
      if (m.Lines.Count > 150) and (op < 50) then op := 40;
      case op of
        0..29:
          begin desc := 'Add'; m.Lines.Add(RandomLine(R)); end;
        30..36:
          begin
            desc := 'batch of appends';
            m.Lines.BeginUpdate;
            for i := 0 to Next(R, 6) do m.Lines.Add(RandomLine(R));
            m.Lines.EndUpdate;
          end;
        37..39:
          begin
            desc := 'AddStrings';
            more.Clear;
            for i := 0 to Next(R, 4) do more.Add(RandomLine(R));
            m.Lines.AddStrings(more);
          end;
        40..54:
          begin desc := 'Delete(0)'; FrontDeleteMaybe; end;
        55..60:
          begin
            desc := 'batch of appends and front deletes';
            m.Lines.BeginUpdate;
            n := Next(R, 8);
            for i := 0 to n do
              if Next(R, 2) = 0 then m.Lines.Add(RandomLine(R)) else FrontDeleteMaybe;
            m.Lines.EndUpdate;
          end;
        61..63:
          begin desc := 'Insert(Count)'; m.Lines.Insert(m.Lines.Count, RandomLine(R)); end;
        64..67:
          begin
            desc := 'Insert in the middle';
            m.Lines.Insert(Next(R, m.Lines.Count + 1), RandomLine(R));
          end;
        68..71:
          begin
            desc := 'Delete in the middle or at the end';
            if m.Lines.Count > 0 then m.Lines.Delete(Next(R, m.Lines.Count));
          end;
        72..75:
          begin
            desc := 'Lines[i] :=';
            if m.Lines.Count > 0 then m.Lines[Next(R, m.Lines.Count)] := RandomLine(R);
          end;
        76:
          begin desc := 'Clear'; m.Lines.Clear; end;
        77..80:
          begin
            desc := 'batch mixing appends with a middle edit';
            m.Lines.BeginUpdate;
            m.Lines.Add(RandomLine(R));
            if m.Lines.Count > 1 then
              case Next(R, 4) of
                0: m.Lines[Next(R, m.Lines.Count)] := RandomLine(R);
                1: m.Lines.Insert(Next(R, m.Lines.Count), RandomLine(R));
                2: m.Lines.Delete(1 + Next(R, m.Lines.Count - 1));
                3: m.Lines.Exchange(0, m.Lines.Count - 1);
              end;
            m.Lines.Add(RandomLine(R));
            m.Lines.EndUpdate;
          end;
        81..83:
          begin
            desc := 'nested batches';
            m.Lines.BeginUpdate;
            m.Lines.Add(RandomLine(R));
            m.Lines.BeginUpdate;
            FrontDeleteMaybe;
            m.Lines.Add(RandomLine(R));
            m.Lines.EndUpdate;
            m.Lines.Add(RandomLine(R));
            m.Lines.EndUpdate;
          end;
        84..85:
          begin desc := 'empty batch'; m.Lines.BeginUpdate; m.Lines.EndUpdate; end;
        86:
          begin desc := 'Text :='; m.Lines.Text := RandomLine(R) + LineEnding + RandomLine(R); end;
        87..88:
          begin
            desc := 'Exchange / Move';
            if m.Lines.Count > 2 then
              if Next(R, 2) = 0 then m.Lines.Exchange(0, Next(R, m.Lines.Count))
              else m.Lines.Move(m.Lines.Count - 1, 0);
          end;
        89..91:
          begin
            desc := 'batch with the rows laid out again in the middle';
            m.Lines.BeginUpdate;
            m.Lines.Add(RandomLine(R));
            { A resize lays the rows out and searches for the widest line, both of the lines
              as they are in the middle of the batch. }
            m.Width := m.Width + 1;
            m.ProbePaintState;
            m.Width := m.Width - 1;
            m.WordWrap := not m.WordWrap;   { a new width alone does so with WordWrap only (#698) }
            m.WordWrap := not m.WordWrap;
            m.ProbePaintState;
            m.Lines.Add(RandomLine(R));
            FrontDeleteMaybe;
            m.Lines.EndUpdate;
          end;
        92..93:
          begin
            desc := 'Delete(0) down to one line, then appends';
            while m.Lines.Count > 1 do m.Lines.Delete(0);
            m.Lines.Add(RandomLine(R));
          end;
        94..95:
          begin
            desc := 'Lines.Text of the control itself';
            m.Text := RandomLine(R);
          end;
        96:
          begin
            { Lowering the capacity drops lines and says nothing; the next change is told. }
            desc := 'Capacity below Count, then Add';
            if m.Lines.Count > 3 then m.Lines.Capacity := m.Lines.Count - 2;
            m.Lines.Add(RandomLine(R));
          end;
      else
        begin desc := 'Add without a paint'; m.Lines.Add(RandomLine(R)); m.Lines.Add(RandomLine(R)); end;
      end;
      CheckSame(Format('seed %d step %d (%s, %d lines)', [ASeed, step, desc, m.Lines.Count]), m);
    end;
    { The kept path has to have been taken, many times, or this proved nothing about it. }
    AssertTrue('the kept path was taken ' + IntToStr(m.ChangesKept - kept0) + ' times',
      m.ChangesKept - kept0 > ASteps div 4);
  finally
    more.Free;
    m.Free;
  end;
end;

procedure TMemoLinesAddTest.DifferentialNoWrap;
begin
  RunDifferential(False, 622, 400);
end;

procedure TMemoLinesAddTest.DifferentialNoWrapSecondSeed;
begin
  RunDifferential(False, 20261220, 400);
end;

procedure TMemoLinesAddTest.DifferentialWrap;
begin
  RunDifferential(True, 622, 300);
end;

procedure TMemoLinesAddTest.DifferentialWrapSecondSeed;
begin
  RunDifferential(True, 20261220, 300);
end;

procedure TMemoLinesAddTest.DifferentialWrapNoRoom;
begin
  { Narrower than the padding: no room to wrap in, so a row is a whole line. }
  RunDifferential(True, 7, 150, 4);
end;

initialization
  RegisterTest(TMemoLinesAddTest);
end.
