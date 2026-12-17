unit test.design.cssreference;
{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, tyControls.Design.Css.Reference;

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
  tyControls.Popover;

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

{ #557: the word a title bar reads from its own StyleOverride. }
procedure TStyleOverrideReferenceTest.ATitleBarOffersItsCaptionWord;
var ref: TTyOverrideReference;
begin
  ref := ReferenceFor(TTyTitleBar.Create(nil));
  AssertEquals('TyTitleBar', ref.TypeKey);
  AssertTrue(Has(ref.Tokens, '--titlebar-caption'));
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

initialization
  RegisterTest(TStyleOverrideReferenceTest);
end.
