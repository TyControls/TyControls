unit test.examplelfm;
{$mode objfpc}{$H+}

{ What the example forms (examples/*/*/*.lfm) say, read as text.

  They are written by hand, so they can say things the designer would never write. One such: an
  ItemIndex ahead of the Items it points into. The reader applies properties in the order the
  file gives them, so the index lands on an empty list, is clamped to -1, and the selection is
  gone by the time the items arrive -- the rtl example's button group came up with nothing
  selected. The designer writes Items first (it follows the published order), so only a
  hand-written file gets this wrong, and this sweep is what catches the next one.

  Another: a grid with room for its row numbers (ShowIndicator) that never draws them
  (ShowRowNumbers) shows a blank column at its edge (#675). }

interface

uses
  Classes, SysUtils, fpcunit, testregistry, test.designregistry;

type
  TExampleLfmTest = class(TTestCase)
  private
    procedure IgnoreHandler(Reader: TReader; const AName: string;
      var Address: CodePointer; var Error: Boolean);
    procedure FindControl(Reader: TReader; const AName: string;
      var AClass: TComponentClass);
  published
    procedure TestItemIndexComesAfterItems;
    procedure TestAGridWithARowHeaderNumbersItsRows;
    procedure TestEnergyPreviewLoadsWithoutEvents;
  end;

implementation

uses
  ExtCtrls, LResources, tyControls.Form, tyControls.Panel, tyControls.PaintPanel,
  tyControls.Controller, tyControls.TyLabel, tyControls.Image, tyControls.Shape,
  tyControls.CharImage, tyControls.Icons.Lucide, tyControls.ComboBox,
  tyControls.Segmented, tyControls.GlyphButtons, tyControls.Chart,
  tyControls.Sparkline, tyControls.ProgressBar;

type
  TDesignForm = class(TTyForm);

procedure TExampleLfmTest.IgnoreHandler(Reader: TReader; const AName: string;
  var Address: CodePointer; var Error: Boolean);
begin
  // The IDE loads components without linking the application's handlers.
  Address := nil;
  Error := False;
end;

procedure TExampleLfmTest.FindControl(Reader: TReader; const AName: string;
  var AClass: TComponentClass);
const
  Controls: array[0..15] of TComponentClass = (
    TTyTitleBar, TTyComboBox, TTyPanel, TTyPaintPanel, TTyLabel, TTyGlyphButton,
    TTyChart, TTyShape, TTyCharImage, TTySparkline, TTyImage, TTySegmented,
    TTyProgressBar, TTyLucideIconFont, TTimer, TTyStyleController);
var
  C: TComponentClass;
begin
  for C in Controls do
    if SameText(C.ClassName, AName) then
    begin
      AClass := C;
      Exit;
    end;
end;

procedure TExampleLfmTest.TestEnergyPreviewLoadsWithoutEvents;
var
  Form: TDesignForm;
  Source: TFileStream;
  Binary: TMemoryStream;
  Reader: TReader;
  C: TComponent;
  I, Charts, Trends, Pictures, Bars: Integer;
begin
  Form := TDesignForm.CreateNew(nil);
  Binary := TMemoryStream.Create;
  try
    Form.SetDesigning(True, True);
    Source := TFileStream.Create(RepoRoot + 'examples/modern/energy/energy_window.lfm',
      fmOpenRead or fmShareDenyNone);
    try
      LRSObjectTextToBinary(Source, Binary);
    finally
      Source.Free;
    end;
    Binary.Position := 0;
    Reader := TReader.Create(Binary, 4096);
    try
      Reader.OnFindMethod := @IgnoreHandler;
      Reader.OnFindComponentClass := @FindControl;
      Reader.ReadRootComponent(Form);
    finally
      Reader.Free;
    end;

    Charts := 0;
    Trends := 0;
    Pictures := 0;
    Bars := 0;
    for I := 0 to Form.ComponentCount - 1 do
    begin
      C := Form.Components[I];
      if C is TTyChart then
      begin
        Inc(Charts);
        AssertTrue(C.Name, TTyChart(C).Series.Count > 0);
        AssertTrue(C.Name, Length(TTyChart(C).Series[0].ValueArray) > 1);
      end
      else if C is TTySparkline then
      begin
        Inc(Trends);
        AssertTrue(C.Name, TTySparkline(C).Count > 1);
      end
      else if C is TTyImage then
      begin
        Inc(Pictures);
        AssertTrue(C.Name, TTyImage(C).Picture.Width > 0);
      end
      else if C is TTyProgressBar then
      begin
        Inc(Bars);
        AssertTrue(C.Name, TTyProgressBar(C).Position > 0);
      end
      else if C is TTimer then AssertFalse(C.Name, TTimer(C).Enabled);
    end;
    AssertEquals('Supply, solar, history and comparison', 4, Charts);
    AssertEquals('Headline trends', 6, Trends);
    AssertEquals('Power sources and campus', 4, Pictures);
    AssertEquals('Zone loads', 5, Bars);
    AssertEquals('The campus and total agree',
      (Form.FindComponent('LoadValue') as TTyLabel).Caption + ' kW',
      (Form.FindComponent('CampusPower') as TTyLabel).Caption);
    AssertTrue('Events have text', (Form.FindComponent('Event1Text') as TTyLabel).Caption <> '');
  finally
    Binary.Free;
    Form.Free;
  end;
end;

procedure TExampleLfmTest.TestItemIndexComesAfterItems;
var
  files: TStringList;
  lines: TStringList;
  sr: TSearchRec;
  root, dir, f, s, bad: string;
  i, k, depth, idxLine, itemsLine, scanned: Integer;
  objIndent: array of Integer;
  objIdx, objItems: array of Integer;
  objName: array of string;

  function IndentOf(const L: string): Integer;
  begin
    Result := 1;
    while (Result <= Length(L)) and (L[Result] = ' ') do Inc(Result);
    Dec(Result);
  end;

begin
  root := IncludeTrailingPathDelimiter(RepoRoot) + 'examples' + PathDelim;
  files := ExampleProjectDirs;   // examples/<group>/<name>, the classic and the modern ones
  lines := TStringList.Create;
  bad := '';
  scanned := 0;
  try
    for i := 0 to files.Count - 1 do
    begin
      dir := IncludeTrailingPathDelimiter(root + files[i]);
      if FindFirst(dir + '*.lfm', faAnyFile, sr) <> 0 then Continue;
      try
        repeat
          f := dir + sr.Name;
          Inc(scanned);
          lines.LoadFromFile(f);
          depth := 0;
          SetLength(objIndent, 0);
          SetLength(objIdx, 0);
          SetLength(objItems, 0);
          SetLength(objName, 0);
          for k := 0 to lines.Count - 1 do
          begin
            s := Trim(lines[k]);
            if (Pos('object ', s) = 1) or (Pos('inherited ', s) = 1) or (Pos('inline ', s) = 1) then
            begin
              Inc(depth);
              SetLength(objIndent, depth);
              SetLength(objIdx, depth);
              SetLength(objItems, depth);
              SetLength(objName, depth);
              objIndent[depth - 1] := IndentOf(lines[k]);
              objIdx[depth - 1] := -1;
              objItems[depth - 1] := -1;
              objName[depth - 1] := s;
            end
            else if (s = 'end') and (depth > 0) and (IndentOf(lines[k]) = objIndent[depth - 1]) then
            begin
              idxLine := objIdx[depth - 1];
              itemsLine := objItems[depth - 1];
              if (idxLine >= 0) and (itemsLine >= 0) and (idxLine < itemsLine) then
                bad := bad + Format('%s:%d  %s', [ExtractRelativePath(root, f), idxLine + 1,
                  objName[depth - 1]]) + LineEnding;
              Dec(depth);
            end
            else if (depth > 0) and (IndentOf(lines[k]) = objIndent[depth - 1] + 2) then
            begin
              if Pos('ItemIndex =', s) = 1 then objIdx[depth - 1] := k;
              if (Pos('Items.Strings', s) = 1) or (Pos('Items =', s) = 1) then
                objItems[depth - 1] := k;
            end;
          end;
        until FindNext(sr) <> 0;
      finally
        FindClose(sr);
      end;
    end;
    AssertTrue(Format('the sweep must read the example forms, and it read %d', [scanned]),
      scanned > 20);
    AssertEquals('example forms that set ItemIndex before the Items it points into:' +
      LineEnding + bad, '', bad);
  finally
    lines.Free;
    files.Free;
  end;
end;

procedure TExampleLfmTest.TestAGridWithARowHeaderNumbersItsRows;
var
  files, lines: TStringList;
  sr: TSearchRec;
  root, dir, bad: string;
  i, k, indent, headers: Integer;

  function IndentOf(const L: string): Integer;
  begin
    Result := Length(L) - Length(TrimLeft(L));
  end;

  { Says whether the object that line AFrom belongs to has the property line AText. }
  function SameObjectSays(AFrom: Integer; const AText: string): Boolean;
  var
    step, n: Integer;
  begin
    Result := False;
    for step := 0 to 1 do
    begin
      n := AFrom;
      while (n >= 0) and (n < lines.Count) and (IndentOf(lines[n]) >= indent) do
      begin
        if (IndentOf(lines[n]) = indent) and (Trim(lines[n]) = AText) then Exit(True);
        if step = 0 then Inc(n) else Dec(n);
      end;
    end;
  end;

begin
  root := IncludeTrailingPathDelimiter(RepoRoot) + 'examples' + PathDelim;
  files := ExampleProjectDirs;
  lines := TStringList.Create;
  bad := '';
  headers := 0;
  try
    for i := 0 to files.Count - 1 do
    begin
      dir := IncludeTrailingPathDelimiter(root + files[i]);
      if FindFirst(dir + '*.lfm', faAnyFile, sr) <> 0 then Continue;
      try
        repeat
          lines.LoadFromFile(dir + sr.Name);
          for k := 0 to lines.Count - 1 do
          begin
            if Trim(lines[k]) <> 'ShowIndicator = True' then Continue;
            Inc(headers);
            indent := IndentOf(lines[k]);
            if not SameObjectSays(k, 'ShowRowNumbers = True') then
              bad := bad + Format('%s:%d', [files[i] + PathDelim + sr.Name, k + 1]) + LineEnding;
          end;
        until FindNext(sr) <> 0;
      finally
        FindClose(sr);
      end;
    end;
    AssertTrue(Format('the sweep must find grids with a row header, and it found %d', [headers]),
      headers > 5);
    AssertEquals('example grids whose row header is blank:' + LineEnding + bad, '', bad);
  finally
    lines.Free;
    files.Free;
  end;
end;

initialization
  RegisterTest(TExampleLfmTest);
end.
