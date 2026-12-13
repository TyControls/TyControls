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
    procedure ButtonOffersItsFrameAndText;
    procedure ACheckBoxDrawsItsOwnRing;
    procedure GraphicControlsOnlyOfferWhatTheyPaint;
    procedure TreeInheritsLocalTokensButNotOtherLists;
    procedure GroupPanelSeparatesLocalAndThemeMetrics;
    procedure GridIncludesPartsButNotThemeOnlyMetrics;
    procedure TabsOfferTheirLocalCloseButtonSettings;
    procedure APageHasNoRibbonTabsOfItsOwn;
  end;

implementation

uses
  tyControls.StyleModel, tyControls.Css.Catalog, tyControls.Controller, tyControls.Button,
  tyControls.Shape, tyControls.CharImage, tyControls.ShellTreeView, tyControls.ListGroupPanel,
  tyControls.CheckBox,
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

initialization
  RegisterTest(TStyleOverrideReferenceTest);
end.
