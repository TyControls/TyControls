unit test.design.cssreference;
{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Forms, fpcunit, testregistry, test.designregistry,
  tyControls.Design.Css.Reference;

type
  TStyleOverrideReferenceTest = class(TTestCase)
  published
    procedure ControllerOffersTheWholeStylesheet;
    procedure UnknownKeysKeepTheFullReference;
    procedure RegisteredDescendantsKeepTheirKeyAndUseTheParentReference;
    procedure ADBMemoOffersMemoTokens;
    procedure ControlsSharingAKeyKeepTheirOwnTokens;
    procedure MainControlsOfferTheirLocalTokens;
    procedure ButtonOffersItsFrameAndText;
    procedure ACheckBoxDrawsItsOwnRing;
    procedure GraphicControlsOnlyOfferWhatTheyPaint;
    procedure TreeInheritsLocalTokensButNotOtherLists;
    procedure GroupPanelSeparatesLocalAndThemeMetrics;
    procedure GridIncludesPartsButNotThemeOnlyMetrics;
    procedure TabsOfferTheirLocalCloseButtonSettings;
    procedure APageHasNoRibbonTabsOfItsOwn;
    procedure ATitleBarOffersItsCaptionWord;
    procedure ARichEditOffersItsSpellingColour;
    procedure AFormOffersWhatAWindowPaints;
    procedure ADialogUsesTheFormReference;
    procedure APopoverOffersWhatItsBubblePaints;
    procedure APopoverSeedsValuesFromItsOwnController;
    procedure EveryTokenAControlReadsIsOffered;
    procedure AButtonGroupOffersItsOpacity;
    procedure ATabSetOffersItsOpacity;   // #763
    procedure AControlWithScrollBarsOffersTheirArrows;
  end;

implementation

uses
  tyControls.StyleModel, tyControls.Css.AddOns, tyControls.Controller, tyControls.Button,
  tyControls.DB.Edits, tyControls.CheckListBox, tyControls.CheckComboBox,
  tyControls.ComboBox, tyControls.ListBox, tyControls.ToolBar,
  tyControls.ColorPalette, tyControls.RichEdit,
  tyControls.Shape, tyControls.CharImage, tyControls.ShellTreeView, tyControls.ListGroupPanel,
  tyControls.CheckBox,
  tyControls.Grid, tyControls.PageControl, tyControls.Ribbon, tyControls.Form, tyControls.Dialogs,
  tyControls.Popover, tyControls.ScrollBar, tyControls.ScrollBox, tyControls.ButtonGroup,
  tyControls.TabSet, tyControls.DB.CtrlGrid;

type
  TThirdPartyButton = class(TTyCustomButton)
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
  AssertEquals(Length(TyCatalogAllTokens), Length(ref.Tokens));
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
  AssertEquals(Length(TyCatalogAllTokens), Length(ref.Tokens));
end;

procedure TStyleOverrideReferenceTest.RegisteredDescendantsKeepTheirKeyAndUseTheParentReference;
var ref: TTyOverrideReference;
begin
  TyRegisterTypeKeyParent('ThirdPartyButton', 'TyButton');
  try
    ref := ReferenceFor(TThirdPartyButton.Create(nil));
    AssertEquals('ThirdPartyButton', ref.TypeKey);
    AssertTrue(Has(ref.Properties, 'font-weight'));
    AssertFalse(Has(ref.Properties, 'window-frame'));
    AssertFalse(Has(ref.Tokens, '--grid-hover'));
  finally
    TyUnregisterTypeKeyParent('ThirdPartyButton');
  end;
end;

procedure TStyleOverrideReferenceTest.ADBMemoOffersMemoTokens;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyDBMemo.Create(nil));
  AssertEquals('TyDBMemo', ref.TypeKey);
  AssertTrue(Has(ref.Tokens, '--memo-tab-size'));
  AssertFalse(Has(ref.Tokens, '--grid-hover'));
end;

procedure TStyleOverrideReferenceTest.ControlsSharingAKeyKeepTheirOwnTokens;
var plain, checks: TTyOverrideReference;
begin
  plain := ReferenceFor(TTyListBox.Create(nil));
  checks := ReferenceFor(TTyCheckListBox.Create(nil));
  AssertEquals(plain.TypeKey, checks.TypeKey);
  AssertFalse(Has(plain.Tokens, '--checklist-header-color'));
  AssertTrue(Has(checks.Tokens, '--checklist-header-color'));
  AssertFalse(Has(plain.Tokens, '--checkbox-size'));
  AssertTrue(Has(checks.Tokens, '--checkbox-size'));
  plain := ReferenceFor(TTyComboBox.Create(nil));
  checks := ReferenceFor(TTyCheckComboBox.Create(nil));
  AssertEquals(plain.TypeKey, checks.TypeKey);
  AssertFalse(Has(plain.Tokens, '--checkbox-size'));
  AssertTrue(Has(checks.Tokens, '--checkbox-size'));
  plain := ReferenceFor(TTyButton.Create(nil));
  checks := ReferenceFor(TTyToolButton.Create(nil));
  AssertFalse(Has(plain.Tokens, '--toolbar-marked-background'));
  AssertTrue(Has(checks.Tokens, '--toolbar-marked-background'));
end;

procedure TStyleOverrideReferenceTest.MainControlsOfferTheirLocalTokens;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyColorPalette.Create(nil));
  AssertTrue(Has(ref.Tokens, '--colorpalette-swatch-size'));
  AssertFalse(Has(ref.Tokens, '--grid-hover'));
  ref := ReferenceFor(TTyRichEdit.Create(nil));
  AssertTrue(Has(ref.Tokens, '--paper-ink'));
  AssertFalse(Has(ref.Tokens, '--memo-tab-size'));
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
  AssertFalse(Has(ref.Properties, 'window-frame'));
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

{ #753: the bars a control is made with ask it for the token (TTyCustomScrollBar.ArrowColor). }
procedure TStyleOverrideReferenceTest.AControlWithScrollBarsOffersTheirArrows;

  procedure Offered(ATarget: TComponent; AYes: Boolean);
  var
    name: string;
  begin
    name := ATarget.ClassName;
    AssertEquals(name, AYes, Has(ReferenceFor(ATarget).Tokens, '--scrollbar-arrow'));
  end;

begin
  Offered(TTyScrollBar.Create(nil), True);
  Offered(TTyListBox.Create(nil), True);
  Offered(TTyCheckListBox.Create(nil), True);
  Offered(TTyDBMemo.Create(nil), True);
  Offered(TTyRichEdit.Create(nil), True);
  Offered(TTyStringGrid.Create(nil), True);
  Offered(TTyShellTreeView.Create(nil), True);
  Offered(TTyScrollBox.Create(nil), True);
  Offered(TTyListGroupPanel.Create(nil), True);
  Offered(TTyButtonGroup.Create(nil), True);
  Offered(TTyDBCtrlGrid.Create(nil), True);
  Offered(TTyButton.Create(nil), False);
  Offered(TTyCheckBox.Create(nil), False);
end;

procedure TStyleOverrideReferenceTest.AButtonGroupOffersItsOpacity;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyButtonGroup.Create(nil));
  AssertTrue(Has(ref.Properties, 'opacity'));
end;

procedure TStyleOverrideReferenceTest.ATabSetOffersItsOpacity;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyTabSet.Create(nil));
  AssertTrue(Has(ref.Properties, 'opacity'));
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
  AssertTrue(Has(ref.Tokens, '--tab-line-size'));
  AssertTrue(Has(ref.Tokens, '--tab-line-color'));
  AssertTrue(Has(ref.Tokens, '--tab-line-edge'));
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

{ #557, #712: the word and the size a title bar reads from its own StyleOverride. }
procedure TStyleOverrideReferenceTest.ATitleBarOffersItsCaptionWord;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyTitleBar.Create(nil));
  AssertEquals('TyTitleBar', ref.TypeKey);
  AssertTrue(Has(ref.Tokens, '--titlebar-caption'));
  AssertTrue(Has(ref.Tokens, '--titlebar-button-icon-size'));
  AssertFalse(Has(ref.Tokens, '--memo-tab-size'));
end;

{ The colour of the spelling marks is read from the control's own StyleOverride before the
  theme (tyControls.RichEdit, TyRichSpellingToken), so the editor has to offer it; #561. }
procedure TStyleOverrideReferenceTest.ARichEditOffersItsSpellingColour;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyRichEdit.Create(nil));
  AssertEquals('TyRichEdit', ref.TypeKey);
  AssertTrue('the name the control reads', Has(ref.Tokens, TyRichSpellingToken));
  AssertTrue('and the other words of its own stay', Has(ref.Tokens, '--richedit-colors'));
end;

{ #570: the StyleOverride editor on a TTyForm lists what the window consumes -- every kind of
  background, the themed frame stroke, the window switches and the ink -- and nothing a control
  paints that a form does not (padding, font, outline, a control's drop shadow, glass on itself). }
procedure TStyleOverrideReferenceTest.AFormOffersWhatAWindowPaints;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyForm.CreateNew(nil));
  AssertFalse(ref.SelectorMode);
  AssertEquals('TyForm', ref.TypeKey);
  AssertTrue(Has(ref.Properties, 'background'));
  AssertTrue(Has(ref.Properties, 'background-image'));
  AssertTrue(Has(ref.Properties, 'background-size'));
  AssertTrue(Has(ref.Properties, 'border'));
  AssertTrue(Has(ref.Properties, 'border-color'));
  AssertTrue(Has(ref.Properties, 'border-width'));
  AssertTrue(Has(ref.Properties, 'border-radius'));
  AssertTrue(Has(ref.Properties, 'window-shadow'));
  AssertTrue(Has(ref.Properties, 'window-frame'));
  AssertTrue(Has(ref.Properties, 'background-under-titlebar'));
  AssertTrue(Has(ref.Properties, 'color'));
  AssertFalse(Has(ref.Properties, 'padding'));
  AssertFalse(Has(ref.Properties, 'font-size'));
  AssertFalse(Has(ref.Properties, 'outline'));
  AssertFalse(Has(ref.Properties, 'shadow'));
  AssertFalse(Has(ref.Properties, 'glass-blur'));
  AssertFalse(Has(ref.Properties, 'border-style'));
  AssertFalse(Has(ref.Tokens, '--over-parent-chrome'));
  AssertFalse(Has(ref.Tokens, '--grid-hover'));
end;

{ TTyDialog resolves the same key with its own variant: same reference. }
procedure TStyleOverrideReferenceTest.ADialogUsesTheFormReference;
var form, dialog: TTyOverrideReference;
begin
  form := ReferenceFor(TTyForm.CreateNew(nil));
  dialog := ReferenceFor(TTyDialog.CreateNew(nil));
  AssertEquals('TyForm', dialog.TypeKey);
  AssertEquals(Length(form.Properties), Length(dialog.Properties));
  AssertTrue(Has(dialog.Properties, 'window-frame'));
  AssertFalse(Has(dialog.Properties, 'padding'));
end;

{ #574: a popover is not ITyStyleable, so its key comes from its class function. The reference
  lists what RenderTo, LayoutIn and TitleFont read off the resolved set -- background, border
  colour / width / radius, padding, opacity, and the title's ink and font -- and the popover's
  own '--' metrics; not what it never draws (a drop shadow, glass, an outline, a border style)
  nor a control's or a window's settings. }
procedure TStyleOverrideReferenceTest.APopoverOffersWhatItsBubblePaints;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyPopover.Create(nil));
  AssertFalse(ref.SelectorMode);
  AssertEquals('TyPopover', ref.TypeKey);
  AssertTrue(Has(ref.Properties, 'background'));
  AssertTrue(Has(ref.Properties, 'background-image'));
  AssertTrue(Has(ref.Properties, 'border'));
  AssertTrue(Has(ref.Properties, 'border-color'));
  AssertTrue(Has(ref.Properties, 'border-width'));
  AssertTrue(Has(ref.Properties, 'border-radius'));
  AssertTrue(Has(ref.Properties, 'padding'));
  AssertTrue(Has(ref.Properties, 'opacity'));
  AssertTrue(Has(ref.Properties, 'color'));
  AssertTrue(Has(ref.Properties, 'font-family'));
  AssertTrue(Has(ref.Properties, 'font-size'));
  AssertTrue(Has(ref.Properties, 'font-weight'));
  AssertFalse(Has(ref.Properties, 'shadow'));
  AssertFalse(Has(ref.Properties, 'glass-blur'));
  AssertFalse(Has(ref.Properties, 'outline'));
  AssertFalse(Has(ref.Properties, 'border-style'));
  AssertFalse(Has(ref.Properties, 'render-style'));
  AssertFalse(Has(ref.Properties, 'window-shadow'));
  AssertTrue(Has(ref.Tokens, TyPopoverArrowSizeVar));
  AssertTrue(Has(ref.Tokens, TyPopoverOffsetVar));
  AssertTrue(Has(ref.Tokens, TyPopoverTitleGapVar));
  AssertTrue(Has(ref.Tokens, TyPopoverMoveDistanceVar));
  AssertTrue(Has(ref.Tokens, TyPopoverShowDurationVar));
  AssertTrue(Has(ref.Tokens, TyPopoverHideDurationVar));
  AssertEquals('only the popover''s own tokens', 6, Length(ref.Tokens));
  AssertFalse(Has(ref.Tokens, '--over-parent-chrome'));
end;

{ #574: the value the editor seeds a declaration with comes from the popover's OWN controller,
  not the process-wide default (TyEffectiveController answers nil for a non-control). }
procedure TStyleOverrideReferenceTest.APopoverSeedsValuesFromItsOwnController;
const
  Mark = '#123456';
var
  pop: TTyPopover;
  own: TTyStyleController;
  key: string;
  ctrl: TTyCustomStyleController;
begin
  own := TTyStyleController.Create(nil);
  pop := TTyPopover.Create(nil);
  try
    own.StyleOverride := 'TyPopover { border-color: ' + Mark + '; }';
    AssertTrue('the default theme must not already answer the mark',
      TyOverrideCurrentValue(TyDefaultController, 'TyPopover', 'border-color') <> Mark);
    AssertTrue(TyDefaultController = TyDesignController(pop));   // no Controller of its own
    pop.Controller := own;
    AssertTrue(TyDesignStyleTarget(pop, key, ctrl));
    AssertEquals('TyPopover', key);
    AssertTrue(own = ctrl);
    AssertTrue(own = TyDesignController(pop));
    AssertEquals(Mark, TyOverrideCurrentValue(TyDesignController(pop), key, 'border-color'));
  finally
    pop.Free;
    own.Free;
  end;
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

{ The code of AFile with its comments blanked: the implementation part, for a unit. }
function SourceCode(const AFile: string; AWhole: Boolean): string;
var
  s: TStringList;
  p: Integer;
begin
  s := TStringList.Create;
  try
    s.LoadFromFile(AFile);
    Result := CodeOf(s.Text);
  finally
    s.Free;
  end;
  if AWhole or not SameText(ExtractFileExt(AFile), '.pas') then Exit;
  p := Pos(#10'implementation', LowerCase(Result));
  if p > 0 then Delete(Result, 1, p);
end;

{ The identifier at AAt in S, '' when there is none. }
function IdentAt(const S: string; AAt: Integer): string;
var e: Integer;
begin
  e := AAt;
  while (e <= Length(S)) and (S[e] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(e);
  Result := Copy(S, AAt, e - AAt);
end;

{ Every token literal of S between AFrom and ATo. }
procedure AddLiterals(const S: string; AFrom, ATo: Integer; ADest: TStrings);
var p, e: Integer;
begin
  p := PosEx('''--', S, AFrom);
  while (p > 0) and (p < ATo) do
  begin
    e := PosEx('''', S, p + 1);
    if e = 0 then Exit;
    ADest.Add(Copy(S, p + 1, e - p - 1));
    p := PosEx('''--', S, e + 1);
  end;
end;

{ The tokens the constant AName stands for, in ACode: one for a string, all of them for an array
  (whose items may be constants themselves). Nothing for what is no constant: a parameter, a
  variable or a function's result is not followed. }
procedure ResolveConst(const ACode, ALower, AName: string; ADest: TStrings; ADepth: Integer = 0);
var
  p, q, e, i: Integer;
  list, item: string;
begin
  if (AName = '') or (ADepth > 2) then Exit;
  p := Pos(LowerCase(AName), ALower);
  while p > 0 do
  begin
    q := p + Length(AName);
    if ((p = 1) or not (ALower[p - 1] in ['a'..'z', '0'..'9', '_', '.'])) and
       (IdentAt(ALower, p) = LowerCase(AName)) then
    begin
      { "= 'x'", ": string = 'x'" or ": array[..] of string = (" }
      while (q <= Length(ALower)) and (ALower[q] <= ' ') do Inc(q);
      if (q < Length(ALower)) and (ALower[q] = ':') and (ALower[q + 1] <> '=') then
        while (q <= Length(ALower)) and not (ALower[q] in ['=', ';', ')']) do Inc(q);
      if (q <= Length(ALower)) and (ALower[q] = '=') then
      begin
        Inc(q);
        while (q <= Length(ALower)) and (ALower[q] <= ' ') do Inc(q);
        if Copy(ACode, q, 3) = '''--' then
        begin
          e := PosEx('''', ACode, q + 1);
          ADest.Add(Copy(ACode, q + 1, e - q - 1));
          Exit;
        end;
        if (q <= Length(ALower)) and (ALower[q] = '(') then
        begin
          e := PosEx(')', ACode, q);
          AddLiterals(ACode, q, e, ADest);
          list := Copy(ACode, q + 1, e - q - 1);
          for i := 1 to WordCount(list, [',']) do
          begin
            item := Trim(ExtractWord(i, list, [',']));
            if (item <> '') and (item[1] in ['A'..'Z', 'a'..'z', '_']) then
              ResolveConst(ACode, ALower, item, ADest, ADepth + 1);
          end;
          Exit;
        end;
      end;
    end;
    p := PosEx(LowerCase(AName), ALower, p + 1);
  end;
end;

{ The class whose method the code at AAt is in: the last header "procedure TFoo.Bar" at the start
  of a line before it. A routine of no class answers with its own name. }
function OwnerAt(const ACode: string; AAt: Integer): string;
const
  Heads: array[0..3] of string = ('procedure ', 'function ', 'constructor ', 'destructor ');
var
  ls, i: Integer;
  line: string;
begin
  Result := '';
  ls := AAt;
  while ls > 1 do
  begin
    Dec(ls);
    while (ls > 1) and (ACode[ls - 1] <> #10) do Dec(ls);
    line := Copy(ACode, ls, 200);
    if AnsiStartsText('class ', line) then Delete(line, 1, 6);
    for i := Low(Heads) to High(Heads) do
      if AnsiStartsText(Heads[i], line) then Exit(IdentAt(line, Length(Heads[i]) + 1));
  end;
end;

{ #558. The lists in tyControls.Design.Css.Reference are written by hand, and the tests above
  only say what the lists say. This one reads the sources: every token a class reads through
  StyleMetric, StyleToken or StyleColor -- which ask the control's own StyleOverride first -- has
  to be in the reference of every registered control that is one, or the editor stops offering a
  token that works, and nothing says so. What the common bases read serves the controls that use
  it, so one control offering it is enough. }
procedure TStyleOverrideReferenceTest.EveryTokenAControlReadsIsOffered;
const
  Readers: array[0..5] of string = ('stylemetric(', 'styletoken(', 'stylecolor(',
    'ownstylemetric(', 'ownstyletoken(', 'ownstylecolor(');
  { Classes and routines that read tokens and that no registered control is or descends from:
    the parts inside a control, and the rows of the About dialog. A new name here means a class
    this test cannot check: register it, or see to its control's list by hand. }
  Parts = ';TTyDBLookupPopupList;TTyPagePreview;LayoutCommandLink;TTyCheckComboPopupList;' +
    'TTyAboutRow;TTyAboutForm;TTyTabCloseButton;TTyScrollBoxBar;TyOverParentChrome;' +
    'TTyControlListSelectionOptions;';
var
  files, found, names, reads, seen: TStringList;
  all, lower, code, lc, owner, token, missing: string;
  i, k, p, q, swept: Integer;
  cls: TPersistentClass;
  walk: TClass;
  form: TForm;
  ref: TTyOverrideReference;

  function IsBase(const AName: string): Boolean;
  begin
    Result := SameText(AName, 'TTyCustomControl') or SameText(AName, 'TTyGraphicControl');
  end;

begin
  files := LibrarySourceFiles;
  found := TStringList.Create;
  names := TStringList.Create;
  reads := TStringList.Create;    { owner=token }
  seen := TStringList.Create;     { the reads some registered control answers for }
  reads.Sorted := True;
  reads.Duplicates := dupIgnore;
  seen.Sorted := True;
  seen.Duplicates := dupIgnore;
  missing := '';
  try
    files.Sort;
    all := '';
    for i := 0 to files.Count - 1 do
      if Pos('.Icons.Lucide', files[i]) = 0 then
        all := all + SourceCode(files[i], True) + #10;
    lower := LowerCase(all);
    for i := 0 to files.Count - 1 do
    begin
      if Pos('.Icons.Lucide', files[i]) > 0 then Continue;
      code := SourceCode(files[i], False);
      lc := LowerCase(code);
      for k := Low(Readers) to High(Readers) do
      begin
        p := Pos(Readers[k], lc);
        while p > 0 do
        begin
          if (p = 1) or not (lc[p - 1] in ['a'..'z', '0'..'9', '_']) then
          begin
            q := p + Length(Readers[k]);
            while (q <= Length(lc)) and (lc[q] <= ' ') do Inc(q);
            found.Clear;
            if Copy(code, q, 3) = '''--' then
              found.Add(Copy(code, q + 1, PosEx('''', code, q + 1) - q - 1))
            else
              ResolveConst(all, lower, IdentAt(code, q), found);
            if found.Count > 0 then
            begin
              owner := OwnerAt(code, p);
              for token in found do reads.Add(owner + '=' + token);
            end;
          end;
          p := PosEx(Readers[k], lc, p + 1);
        end;
      end;
    end;
    AssertTrue(Format('the sweep finds what the controls read: %d tokens', [reads.Count]),
      reads.Count > 150);

    CollectRegisteredClassNames(names);
    swept := 0;
    for i := 0 to names.Count - 1 do
    begin
      cls := GetClass(names[i]);
      if (cls = nil) or not cls.InheritsFrom(TComponent) or cls.InheritsFrom(TCustomForm) then
        Continue;
      form := TForm.CreateNew(nil);
      try
        ref := TyOverrideReference(TComponentClass(cls).Create(form));
      finally
        form.Free;
      end;
      if ref.SelectorMode or (ref.TypeKey = '') then Continue;
      Inc(swept);
      for k := 0 to reads.Count - 1 do
      begin
        walk := cls;
        while (walk <> nil) and not SameText(walk.ClassName, reads.Names[k]) do
          walk := walk.ClassParent;
        if walk = nil then Continue;
        token := reads.ValueFromIndex[k];
        if Has(ref.Tokens, token) then
          seen.Add(reads[k])
        else if not IsBase(reads.Names[k]) then
        begin
          seen.Add(reads[k]);
          missing := missing + LineEnding + '  ' + names[i] + ' (' + ref.TypeKey + '): ' + token +
            ', read by ' + reads.Names[k];
        end;
      end;
    end;
    AssertTrue(Format('the sweep covers the palette: %d controls', [swept]), swept > 100);
    for k := 0 to reads.Count - 1 do
      if (seen.IndexOf(reads[k]) < 0) and (Pos(';' + reads.Names[k] + ';', Parts) = 0) then
        missing := missing + LineEnding + '  ' + reads[k] + ': no registered control offers it';
    AssertEquals('tokens a control reads and its StyleOverride reference does not offer:' +
      missing, '', missing);
  finally
    seen.Free;
    reads.Free;
    names.Free;
    found.Free;
    files.Free;
  end;
end;

initialization
  RegisterTest(TStyleOverrideReferenceTest);
end.
