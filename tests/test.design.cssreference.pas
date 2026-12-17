unit test.design.cssreference;
{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, FileUtil, fpcunit, testregistry, test.designregistry,
  tyControls.Design.Css.Reference;

type
  TStyleOverrideReferenceTest = class(TTestCase)
  published
    procedure ControllerOffersTheWholeStylesheet;
    procedure UnknownKeysKeepTheFullReference;
    procedure ButtonOffersItsFrameAndText;
    procedure ACheckBoxDrawsItsOwnRing;
    procedure GraphicControlsOnlyOfferWhatTheyPaint;
    procedure TreeInheritsLocalTokensButNotOtherLists;
    procedure GroupPanelSeparatesLocalAndThemeMetrics;
    procedure GridIncludesPartsButNotThemeOnlyMetrics;
    procedure TabsOfferTheirLocalCloseButtonSettings;
    procedure APageHasNoRibbonTabsOfItsOwn;
    procedure ListsWithCheckBoxesOfferTheirSize;
    procedure AKeyAloneGetsTheControlsReference;
    procedure EveryTokenAControlReadsIsOffered;
  end;

implementation

uses
  tyControls.StyleModel, tyControls.Css.Catalog, tyControls.Controller, tyControls.Button,
  tyControls.Shape, tyControls.CharImage, tyControls.ShellTreeView, tyControls.ListGroupPanel,
  tyControls.CheckBox, tyControls.ListBox, tyControls.ComboBox, tyControls.CheckListBox,
  tyControls.CheckComboBox,
  tyControls.Grid, tyControls.PageControl, tyControls.Ribbon;

type
  TThirdPartyButton = class(TTyButton)
  protected
    function GetStyleTypeKey: string; override;
  end;

function TThirdPartyButton.GetStyleTypeKey: string;
begin
  Result := 'ThirdPartyButton';
end;

function ReferenceFor(ATarget: TPersistent): TTyOverrideReference;
begin
  try
    Result := TyOverrideReference(ATarget);
  finally
    ATarget.Free;
  end;
end;

function Has(const AItems: array of string; const AName: string): Boolean;
var item: string;
begin
  for item in AItems do
    if item = AName then Exit(True);
  Result := False;
end;

procedure TStyleOverrideReferenceTest.ControllerOffersTheWholeStylesheet;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyStyleController.Create(nil));
  AssertTrue(ref.SelectorMode);
  AssertEquals(Length(TyKnownStyleProps), Length(ref.Properties));
  AssertEquals(Length(TyCatalogTokens), Length(ref.Tokens));
  AssertTrue(Has(ref.Properties, 'window-shadow'));
  AssertTrue(Has(ref.Tokens, '--accent'));
end;

procedure TStyleOverrideReferenceTest.UnknownKeysKeepTheFullReference;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TThirdPartyButton.Create(nil));
  AssertFalse(ref.SelectorMode);
  AssertEquals('ThirdPartyButton', ref.TypeKey);
  AssertEquals(Length(TyKnownStyleProps), Length(ref.Properties));
  AssertEquals(Length(TyCatalogTokens), Length(ref.Tokens));
end;

procedure TStyleOverrideReferenceTest.ButtonOffersItsFrameAndText;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyButton.Create(nil));
  AssertFalse(ref.SelectorMode);
  AssertEquals('TyButton', ref.TypeKey);
  AssertTrue(Has(ref.Properties, 'background-image'));
  AssertTrue(Has(ref.Properties, 'outline-offset'));
  AssertTrue(Has(ref.Properties, 'padding'));
  AssertTrue(Has(ref.Properties, 'font-weight'));
  AssertFalse(Has(ref.Properties, 'window-shadow'));
  AssertFalse(Has(ref.Properties, 'background-under-titlebar'));
  AssertTrue(Has(ref.Tokens, '--over-parent-chrome'));
  AssertFalse(Has(ref.Tokens, '--grid-hover'));
end;

procedure TStyleOverrideReferenceTest.ACheckBoxDrawsItsOwnRing;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyCheckBox.Create(nil));
  AssertTrue(Has(ref.Properties, 'outline'));
  AssertFalse(Has(ref.Properties, 'outline-offset'));
  AssertFalse(Has(ref.Properties, 'border-style'));
end;

procedure TStyleOverrideReferenceTest.GraphicControlsOnlyOfferWhatTheyPaint;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyShape.Create(nil));
  AssertTrue(Has(ref.Properties, 'background'));
  AssertTrue(Has(ref.Properties, 'border'));
  AssertFalse(Has(ref.Properties, 'border-style'));
  AssertFalse(Has(ref.Properties, 'background-image'));
  AssertFalse(Has(ref.Properties, 'padding'));
  AssertFalse(Has(ref.Properties, 'font-size'));
  ref := ReferenceFor(TTyCharImage.Create(nil));
  AssertTrue(Has(ref.Properties, 'color'));
  AssertTrue(Has(ref.Properties, 'opacity'));
  AssertFalse(Has(ref.Properties, 'border'));
end;

procedure TStyleOverrideReferenceTest.TreeInheritsLocalTokensButNotOtherLists;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyShellTreeView.Create(nil));
  AssertTrue(Has(ref.Tokens, '--treeview-lines-color'));
  AssertTrue(Has(ref.Tokens, '--treeview-margin'));
  AssertTrue(Has(ref.Tokens, '--sort-glyph-size'));
  AssertFalse(Has(ref.Tokens, '--listview-text-margin'));
  AssertFalse(Has(ref.Tokens, '--grid-tree-lines'));
end;

procedure TStyleOverrideReferenceTest.GroupPanelSeparatesLocalAndThemeMetrics;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyListGroupPanel.Create(nil));
  AssertTrue(Has(ref.Tokens, '--listgroup-item-indent'));
  AssertTrue(Has(ref.Tokens, '--listgroup-header-height'));
  AssertTrue(Has(ref.Tokens, '--tool-rule-alpha'));
  AssertFalse(Has(ref.Tokens, '--listgroup-icon-size'));
end;

procedure TStyleOverrideReferenceTest.GridIncludesPartsButNotThemeOnlyMetrics;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyStringGrid.Create(nil));
  AssertTrue(Has(ref.Tokens, '--grid-hover'));
  AssertTrue(Has(ref.Tokens, '--grid-group-footer-color'));
  AssertTrue(Has(ref.Tokens, '--grid-tree-expander'));
  AssertTrue(Has(ref.Tokens, '--sort-glyph-unsorted'));
  AssertFalse(Has(ref.Tokens, '--grid-comment-mark-size'));
  AssertFalse(Has(ref.Tokens, '--treeview-margin'));
  AssertFalse(Has(ref.Properties, 'padding'));
end;

procedure TStyleOverrideReferenceTest.TabsOfferTheirLocalCloseButtonSettings;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyPageControl.Create(nil));
  AssertTrue(Has(ref.Tokens, '--tab-close-show'));
  AssertTrue(Has(ref.Tokens, '--tab-close-hover-background'));
  AssertTrue(Has(ref.Tokens, '--glyph-tab-close'));
  AssertFalse(Has(ref.Tokens, '--memo-tab-size'));
end;

procedure TStyleOverrideReferenceTest.APageHasNoRibbonTabsOfItsOwn;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyRibbonPage.Create(nil));
  AssertEquals('TyRibbon', ref.TypeKey);
  AssertTrue(Has(ref.Properties, 'background'));
  AssertFalse(Has(ref.Properties, 'font-size'));
  AssertFalse(Has(ref.Tokens, '--tab-close-size'));
end;

{ #590. They have the style key of a plain list and a plain combo box, which have no check box. }
procedure TStyleOverrideReferenceTest.ListsWithCheckBoxesOfferTheirSize;
begin
  AssertTrue('check list', Has(ReferenceFor(TTyCheckListBox.Create(nil)).Tokens, '--checkbox-size'));
  AssertTrue('check combo', Has(ReferenceFor(TTyCheckComboBox.Create(nil)).Tokens, '--checkbox-size'));
  AssertFalse('list', Has(ReferenceFor(TTyListBox.Create(nil)).Tokens, '--checkbox-size'));
  AssertFalse('combo', Has(ReferenceFor(TTyComboBox.Create(nil)).Tokens, '--checkbox-size'));
end;

procedure TStyleOverrideReferenceTest.AKeyAloneGetsTheControlsReference;
var
  byKey, byControl: TTyOverrideReference;
  i: Integer;
begin
  byControl := ReferenceFor(TTyButton.Create(nil));
  byKey := TyOverrideReferenceForKey('TyButton');
  AssertEquals('TyButton', byKey.TypeKey);
  AssertFalse(byKey.SelectorMode);
  AssertEquals('as many properties', Length(byControl.Properties), Length(byKey.Properties));
  AssertEquals('as many tokens', Length(byControl.Tokens), Length(byKey.Tokens));
  for i := 0 to High(byKey.Tokens) do
    AssertEquals('the same tokens', byControl.Tokens[i], byKey.Tokens[i]);
  AssertEquals('a key nobody listed keeps the catalogue', Length(TyCatalogTokens),
    Length(TyOverrideReferenceForKey('ThirdPartyButton').Tokens));
end;

{ ---- #558: what the controls read, from their sources ------------------------------------- }

{ S with its comments blanked ({ } nests in this dialect), the string literals kept. }
function CodeOf(const S: string): string;
var
  i, n, depth: Integer;
begin
  Result := S;
  n := Length(S);
  i := 1;
  while i <= n do
    if S[i] = '''' then
    begin
      Inc(i);
      while (i <= n) and (S[i] <> '''') do Inc(i);
      Inc(i);
    end
    else if S[i] = '{' then
    begin
      depth := 0;
      repeat
        if S[i] = '{' then Inc(depth)
        else if S[i] = '}' then Dec(depth);
        if not (S[i] in [#10, #13]) then Result[i] := ' ';
        Inc(i);
      until (i > n) or (depth = 0);
    end
    else if (S[i] = '/') and (i < n) and (S[i + 1] = '/') then
      while (i <= n) and not (S[i] in [#10, #13]) do
      begin
        Result[i] := ' ';
        Inc(i);
      end
    else if (S[i] = '(') and (i < n) and (S[i + 1] = '*') then
    begin
      while (i <= n) and not ((S[i] = '*') and (i < n) and (S[i + 1] = ')')) do
      begin
        if not (S[i] in [#10, #13]) then Result[i] := ' ';
        Inc(i);
      end;
      if i < n then
      begin
        Result[i] := ' ';
        Result[i + 1] := ' ';
      end;
      Inc(i, 2);
    end
    else
      Inc(i);
end;

function IsIdentChar(c: Char): Boolean;
begin
  Result := c in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
end;

{ Every "Name = '--token'" (or "Name: string = '--token'") of ACode into AConsts, the name in
  lower case: the constants a token is read through. }
procedure CollectTokenConsts(const ACode: string; AConsts: TStrings);
var
  p, q, e: Integer;
  name: string;
begin
  p := Pos('''--', ACode);
  while p > 0 do
  begin
    e := PosEx('''', ACode, p + 1);
    q := p - 1;
    while (q > 0) and (ACode[q] in [' ', #9]) do Dec(q);
    if (e > 0) and (q > 0) and (ACode[q] = '=') then
    begin
      Dec(q);
      while (q > 0) and (ACode[q] in [' ', #9]) do Dec(q);
      name := '';
      while (q > 0) and IsIdentChar(ACode[q]) do
      begin
        name := ACode[q] + name;
        Dec(q);
      end;
      while (q > 0) and (ACode[q] in [' ', #9]) do Dec(q);
      if (q > 0) and (ACode[q] = ':') then   { a typed constant: the name is before the type }
      begin
        Dec(q);
        while (q > 0) and (ACode[q] in [' ', #9]) do Dec(q);
        name := '';
        while (q > 0) and IsIdentChar(ACode[q]) do
        begin
          name := ACode[q] + name;
          Dec(q);
        end;
      end;
      if name <> '' then
        AConsts.Values[LowerCase(name)] := Copy(ACode, p + 1, e - p - 1);
    end;
    p := PosEx('''--', ACode, p + 1);
  end;
end;

{ The tokens ACode reads through StyleMetric / StyleToken / StyleColor, which ask the control's
  own StyleOverride first: the first argument, a literal or one of AConsts. A name that comes in
  as a parameter is not followed. }
procedure CollectTokenReads(const ACode: string; AConsts, AReads: TStrings);
const
  Readers: array[0..2] of string = ('stylemetric(', 'styletoken(', 'stylecolor(');
var
  lc, arg: string;
  k, p, q, e: Integer;
begin
  lc := LowerCase(ACode);
  for k := Low(Readers) to High(Readers) do
  begin
    p := Pos(Readers[k], lc);
    while p > 0 do
    begin
      q := p + Length(Readers[k]);
      while (q <= Length(lc)) and (lc[q] in [' ', #9, #10, #13]) do Inc(q);
      arg := '';
      if (q <= Length(lc)) and (lc[q] = '''') then
      begin
        e := PosEx('''', ACode, q + 1);
        if e > 0 then arg := Copy(ACode, q + 1, e - q - 1);
      end
      else
      begin
        e := q;
        while (e <= Length(lc)) and IsIdentChar(lc[e]) do Inc(e);
        arg := AConsts.Values[Copy(lc, q, e - q)];
      end;
      if (Copy(arg, 1, 2) = '--') and (AReads.IndexOf(arg) < 0) then AReads.Add(arg);
      p := PosEx(Readers[k], lc, p + 1);
    end;
  end;
end;

type
  TReferences = array of TTyOverrideReference;

{ The references of the controls a unit holds: by the style key 'Ty' and the unit's name, but for
  the units that hold something else, and by the control itself where its key is another
  control's. Empty: not a control with a StyleOverride to edit (the dialogs). }
function ReferencesOfUnit(const AUnit: string): TReferences;
begin
  Result := nil;
  if Copy(AUnit, 1, 8) = 'Dialogs.' then Exit;
  SetLength(Result, 1);
  case AUnit of
    'TabStrip':
      begin
        SetLength(Result, 2);
        Result[0] := TyOverrideReferenceForKey('TyTabSet');
        Result[1] := TyOverrideReferenceForKey('TyPageControl');
      end;
    'Form':          Result[0] := TyOverrideReferenceForKey('TyTitleBar');
    'CheckListBox':  Result[0] := ReferenceFor(TTyCheckListBox.Create(nil));
    'CheckComboBox': Result[0] := ReferenceFor(TTyCheckComboBox.Create(nil));
  else
    Result[0] := TyOverrideReferenceForKey('Ty' + AUnit);
  end;
end;

{ A key the reference does not list gets the whole catalogue: that offers every token, and says
  nothing about the control. }
function IsListed(const ARef: TTyOverrideReference): Boolean;
begin
  Result := Length(ARef.Tokens) < Length(TyCatalogTokens);
end;

{ #558. The lists in tyControls.Design.Css.Reference are written by hand, and the tests above
  only say what the lists say. This one reads the sources: a token a control reads from its own
  StyleOverride has to be in the reference that control gets -- or the editor stops offering a
  token that works, and nothing says so. tyControls.Base serves every control, so what it reads
  has to be offered to at least one of them. }
procedure TStyleOverrideReferenceTest.EveryTokenAControlReadsIsOffered;
const
  Prefix = 'tyControls.';
var
  files, consts, reads: TStringList;
  code: array of string;
  units: array of string;
  refs, allRefs: TReferences;
  i, j, k, total: Integer;
  missing: string;
  offered: Boolean;
  s: TStringList;
begin
  files := FindAllFiles(RepoRoot + 'source', Prefix + '*.pas', False);
  consts := TStringList.Create;
  reads := TStringList.Create;
  allRefs := nil;
  s := TStringList.Create;
  missing := '';
  total := 0;
  try
    files.Sort;
    SetLength(code, files.Count);
    SetLength(units, files.Count);
    for i := 0 to files.Count - 1 do
    begin
      s.LoadFromFile(files[i]);
      code[i] := CodeOf(s.Text);
      units[i] := ExtractFileName(files[i]);
      units[i] := Copy(units[i], Length(Prefix) + 1, Length(units[i]) - Length(Prefix) - 4);
      CollectTokenConsts(code[i], consts);
      refs := ReferencesOfUnit(units[i]);
      for k := 0 to High(refs) do
        if IsListed(refs[k]) then Insert(refs[k], allRefs, Length(allRefs));
    end;
    for i := 0 to files.Count - 1 do
    begin
      reads.Clear;
      CollectTokenReads(code[i], consts, reads);
      Inc(total, reads.Count);
      if units[i] = 'Base' then
        refs := allRefs
      else
        refs := ReferencesOfUnit(units[i]);
      if Length(refs) = 0 then Continue;
      for j := 0 to reads.Count - 1 do
      begin
        { Base: any control; a unit of its own: every control it holds. }
        offered := units[i] <> 'Base';
        for k := 0 to High(refs) do
          if IsListed(refs[k]) and Has(refs[k].Tokens, reads[j]) then
          begin
            if units[i] = 'Base' then offered := True;
          end
          else if units[i] <> 'Base' then
          begin
            offered := False;
            missing := missing + LineEnding + '  ' + units[i] + ' reads ' + reads[j] +
              ', which the reference of ' + refs[k].TypeKey + ' does not offer';
          end;
        if (units[i] = 'Base') and not offered then
          missing := missing + LineEnding + '  Base reads ' + reads[j] +
            ', which no control''s reference offers';
      end;
    end;
    AssertTrue(Format('the sweep must read the sources, and it read %d units', [files.Count]),
      files.Count > 50);
    AssertTrue(Format('and find what the controls read: %d tokens', [total]), total > 40);
    AssertEquals('tokens a control reads and its reference does not offer:' + missing, '', missing);
  finally
    s.Free;
    reads.Free;
    consts.Free;
    files.Free;
  end;
end;

initialization
  RegisterTest(TStyleOverrideReferenceTest);
end.
