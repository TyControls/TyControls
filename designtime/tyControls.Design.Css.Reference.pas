unit tyControls.Design.Css.Reference;
{$mode objfpc}{$H+}

{ The right-hand reference in the StyleOverride editor. Only the suggestions depend
  on the control. Parsing, completion and the user's declarations stay unrestricted. }
interface

uses Classes, SysUtils;

type
  TTyOverrideReference = record
    TypeKey: string;
    SelectorMode: Boolean;
    Properties, Tokens: TStringArray;
  end;

function TyOverrideReference(ATarget: TPersistent): TTyOverrideReference;
{ #558. The same for a control known by its style key only: what a control of that key is
  offered. '' is the stylesheet's reference, the whole catalogue. }
function TyOverrideReferenceForKey(const ATypeKey: string): TTyOverrideReference;

implementation

uses
  tyControls.Base, tyControls.Controller, tyControls.StyleModel, tyControls.Css.Catalog,
  tyControls.Ribbon, tyControls.CheckListBox, tyControls.CheckComboBox;

type
  { A solid brush and a complete fill have the same tpBackground in the model,
    but only the latter can display an image. }
  TFeature = (solid, imageFill, glass, shadow, ink, edge, edgeWidth, edgeStyle,
    radius, renderStyle, padding, font, outline, outlineOffset, opacity);
  TFeatures = set of TFeature;

function FeaturesFor(const AKey: string; ATarget: TPersistent): TFeatures;
const
  Fill = [solid, imageFill];
  Frame = Fill + [glass, shadow, edge, edgeWidth, edgeStyle, radius, renderStyle,
    outline, outlineOffset, opacity];
  Text = [ink, font];
begin
  { Ribbon pages share the ribbon's theme key but paint only the page ground. }
  if ATarget is TTyRibbonPage then Exit(Fill + [glass]);
  case AKey of
    'TyButton', 'TyGlyphContainerButton', 'TySpeedButton', 'TyRibbonAppMenu',
    'TyLabel', 'TyHtmlLabel', 'TyTag', 'TyEdit', 'TyMemo', 'TySpinEdit',
    'TyComboBox', 'TyDateTimePicker', 'TyListBox', 'TyValueListEditor', 'TyTreeView',
    'TyPanel', 'TyGridPanel', 'TyScrollBox', 'TyControlBar', 'TyCoolBar', 'TyGroupBox',
    'TyToolGroupPanel', 'TyExPanel', 'TyCard', 'TyEmpty', 'TyAlert', 'TyBreadcrumb',
    'TyCascader', 'TyCascaderPanel', 'TyPagination', 'TySteps', 'TyTrackBar',
    'TyTransfer', 'TyPreviewBox', 'TyMenuBar', 'TyMenuView':
      Result := Frame + Text + [padding];
    'TyCheckBox', 'TyRadioButton':
      { The indicator and the focus ring are stroked explicitly. }
      Result := Frame + Text + [padding] - [edgeStyle, outlineOffset];
    'TyGrid', 'TyListView', 'TyListGroupPanel', 'TySegmented', 'TyCalendar',
    'TyHeaderControl', 'TyTitleBar', 'TyToggleSwitch', 'TyChart', 'TyLevelMeter',
    'TyProgressBar', 'TyGauge', 'TyPageControl', 'TyRibbon':
      Result := Frame + Text;
    'TyScrollBar', 'TyImage', 'TyUpDown', 'TySizeBox', 'TySplitter',
    'TySparkline', 'TyCaptionButton', 'TyRibbonGallery':
      Result := Frame + [ink];
    'TyActivityBar', 'TyGridPanelCell', 'TyImageView', 'TyRibbonQuickAccess', 'TyTabSheet':
      Result := Frame;
    'TyTabSet': Result := Text + [edge, edgeWidth, glass];
    'TyShadowLabel', 'TyGlowLabel', 'TyLinkLabel': Result := Text + [opacity, padding];
    'TyDivider': Result := Text + [opacity, padding, edge];
    'TyBadge': Result := Fill + Text + [padding, opacity];
    'TyCharImage', 'TyAnalogClock': Result := [ink, opacity];
    'TyShape', 'TyStarShape', 'TyArrow': Result := [solid, edge, edgeWidth];
    'TyBevel': Result := [solid, edge, ink];
    'TyButtonGroup': Result := Fill + Text + [padding, glass, edge, edgeWidth, radius];
    'TyCalculator', 'TyRibbonGroup': Result := Fill + Text + [radius, glass];
    'TyRibbonBackstage': Result := Fill + Text + [opacity];
    'TyActivityIndicator', 'TyGearActivityIndicator': Result := [solid, opacity];
    'TyMeter': Result := Text + [opacity];
    'TyCircularProgress': Result := Text + [solid, opacity];
    'TyDial', 'TyGearDial': Result := Text + [solid, edgeWidth, glass, opacity];
    'TyLColorPicker', 'TyHSColorPicker': Result := [edge, edgeWidth, ink, opacity, glass];
    'TyRating': Result := [ink, edgeWidth, glass, opacity];
    'TyColorGrid': Result := [edge, ink, glass];
    'TyColorArea': Result := [edge, edgeWidth, ink];
    'TyStatusBar': Result := Fill + Text + [edge, edgeWidth];
    'TyToolBar': Result := Fill + [edge, edgeWidth];
    'TyToolSeparator': Result := Fill + [edge, ink];
    'TyScrollContent': Result := Fill;
    else Result := [];
  end;
end;

function Offers(const AName: string; const AFeatures: TFeatures): Boolean;
begin
  case AName of
    'background': Result := solid in AFeatures;
    'background-image', 'background-size', 'background-blur': Result := imageFill in AFeatures;
    'glass-blur', 'glass-tint': Result := glass in AFeatures;
    'shadow': Result := shadow in AFeatures;
    'color': Result := ink in AFeatures;
    'border': Result := AFeatures * [edge, edgeWidth, edgeStyle] <> [];
    'border-color': Result := edge in AFeatures;
    'border-width': Result := edgeWidth in AFeatures;
    'border-radius': Result := radius in AFeatures;
    'border-style': Result := edgeStyle in AFeatures;
    'render-style': Result := renderStyle in AFeatures;
    'padding': Result := padding in AFeatures;
    'font-family', 'font-size', 'font-weight': Result := font in AFeatures;
    'outline': Result := outline in AFeatures;
    'outline-offset': Result := outlineOffset in AFeatures;
    'opacity': Result := opacity in AFeatures;
    else Result := False;
  end;
end;

procedure AddGridTokens(ANames: TStrings);
var name: string;
begin
  { Grid.ApplyPartTokens reads the named parts of the grid. The root background
    and the comment mark size are read only from the controller. }
  for name in TyCatalogTokens do
    if (Copy(name, 1, 7) = '--grid-') and (name <> '--grid-bg') and
       (name <> '--grid-comment-mark-size') then ANames.Add(name);
  ANames.AddStrings(['--grid-filter-icon-active-color', '--grid-filter-icon-color',
    '--grid-focus-ring-color', '--grid-frozen-shadow-color', '--grid-header-bevel-dark',
    '--grid-header-bevel-light', '--grid-line-h-color', '--grid-line-v-color',
    '--grid-tree-expander', '--grid-tree-lines', '--grid-tree-lines-color',
    '--grid-tree-lines-style', '--grid-tree-root', '--sort-glyph-unsorted',
    '--sort-glyph-unsorted-color']);
end;

procedure AddLocalTokens(const AKey: string; ATarget: TPersistent; ANames: TStrings);
begin
  { Both base classes read this one. Other tokens belong here if the control
    consults its override, even when no built-in theme defines the token. }
  ANames.Add('--over-parent-chrome');
  { #590. Both share the key of a control without check boxes. }
  if (ATarget is TTyCheckListBox) or (ATarget is TTyCheckComboBox) then
    ANames.Add('--checkbox-size');
  if (AKey = 'TyTreeView') or (AKey = 'TyListView') or (AKey = 'TyGrid') then
    ANames.AddStrings(['--sort-glyph', '--sort-glyph-color', '--sort-glyph-size']);
  case AKey of
    'TyTitleBar': ANames.Add('--titlebar-caption');
    'TyMemo': ANames.Add('--memo-tab-size');
    'TyScrollBox': ANames.Add('--scrollbox-bars');
    'TyToolBar': ANames.Add('--toolbar-icon-size');
    'TyTrackBar': ANames.AddStrings(['--track-thickness', '--track-thumb-length',
      '--track-thumb-radius', '--track-thumb-thickness']);
    'TyTabSet', 'TyPageControl':
      ANames.AddStrings(['--tab-close-show', '--tab-close-size', '--tab-close-radius',
        '--tab-close-color', '--tab-close-background', '--tab-close-hover-color',
        '--tab-close-hover-background', '--glyph-tab-close']);
    'TyListGroupPanel':
      ANames.AddStrings(['--listgroup-header-height', '--listgroup-item-height',
        '--listgroup-separator-height', '--listgroup-item-indent', '--listgroup-item-inset',
        '--tool-rule-alpha']);
    'TyListView':
      ANames.AddStrings(['--listview-cell-padding', '--listview-check-size',
        '--listview-group-header-height', '--listview-header-icon-gap',
        '--listview-header-icon-size', '--listview-hgap', '--listview-icon-gap',
        '--listview-icon-label-width', '--listview-label-height', '--listview-large-icon-size',
        '--listview-small-icon-size', '--listview-small-label-width', '--listview-text-margin',
        '--listview-tile-label-width', '--listview-vgap', '--row-height', '--scrollbar-size']);
    'TyTreeView':
      ANames.AddStrings(['--treeview-margin', '--treeview-icon-gap', '--treeview-lines',
        '--treeview-lines-color', '--treeview-lines-style', '--treeview-expander']);
    'TyGrid': AddGridTokens(ANames);
  end;
end;

function ReferenceOf(const ATypeKey: string; ASelectorMode: Boolean;
  ATarget: TPersistent): TTyOverrideReference;
var
  features: TFeatures;
  names: TStringList;
  name: string;
begin
  Result := Default(TTyOverrideReference);
  Result.SelectorMode := ASelectorMode;
  Result.TypeKey := ATypeKey;
  features := FeaturesFor(Result.TypeKey, ATarget);
  names := TStringList.Create;
  try
    { A stylesheet or an unknown third-party key keeps the full catalogue. }
    for name in TyKnownStyleProps do
      if (features = []) or Offers(name, features) then names.Add(name);
    Result.Properties := names.ToStringArray;
    names.Clear;
    if features = [] then
      names.AddStrings(TyCatalogTokens)
    else
    begin
      names.Sorted := True;
      names.Duplicates := dupIgnore;
      AddLocalTokens(Result.TypeKey, ATarget, names);
    end;
    Result.Tokens := names.ToStringArray;
  finally
    names.Free;
  end;
end;

function TyOverrideReference(ATarget: TPersistent): TTyOverrideReference;
var
  styleable: ITyStyleable;
  key: string;
  selectors: Boolean;
begin
  key := '';
  selectors := ATarget is TTyStyleController;
  if not selectors and Supports(ATarget, ITyStyleable, styleable) then
    key := styleable.GetStyleTypeKey;
  Result := ReferenceOf(key, selectors, ATarget);
end;

function TyOverrideReferenceForKey(const ATypeKey: string): TTyOverrideReference;
begin
  Result := ReferenceOf(ATypeKey, False, nil);
end;

end.
