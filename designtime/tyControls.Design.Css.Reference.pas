unit tyControls.Design.Css.Reference;
{$mode objfpc}{$H+}

{ The right-hand reference in the StyleOverride editor. Only the suggestions depend
  on the control. Parsing, completion and the user's declarations stay unrestricted. }
interface

uses Classes, SysUtils, tyControls.Controller;

type
  TTyOverrideReference = record
    TypeKey: string;
    SelectorMode: Boolean;
    Properties, Tokens: TStringArray;
  end;

function TyOverrideReference(ATarget: TPersistent): TTyOverrideReference;

{ The typeKey a design-time editor resolves for ATarget, and the controller it is drawn with
  (nil: the process-wide default). A control, a form or a frame answers through ITyStyleable
  and TyEffectiveController; a popover -- a non-visual component, NOT ITyStyleable: the
  controller's styleable registry holds TControls -- through its class function and its own
  Controller. False for anything else, the stylesheet controller included. }
function TyDesignStyleTarget(ATarget: TPersistent; out AKey: string;
  out AController: TTyCustomStyleController): Boolean;
{ The controller ATarget is drawn with, as TyDesignStyleTarget finds it, else the process-wide
  default: never nil. Its model's base layer is the default theme. }
function TyDesignController(ATarget: TPersistent): TTyCustomStyleController;
{ The theme's CURRENT value of AProp for typeKey AKey under AController, as the StyleOverride
  editor seeds an inserted declaration with it. '' when the theme defines nothing usable there,
  with no controller, or with no single typeKey (controller level). }
function TyOverrideCurrentValue(AController: TTyCustomStyleController;
  const AKey, AProp: string): string;

implementation

uses
  tyControls.Base, tyControls.StyleModel, tyControls.Css.Catalog,
  tyControls.Css.AddOns, tyControls.Button, tyControls.GlyphButtons,
  tyControls.ListBox, tyControls.CheckListBox, tyControls.CheckComboBox, tyControls.TabStrip,
  tyControls.ToolBar, tyControls.Ribbon, tyControls.Popover, tyControls.ScrollBar,
  tyControls.Css.Complete;

type
  { A solid brush and a complete fill have the same tpBackground in the model,
    but only the latter can display an image. }
  TFeature = (solid, imageFill, glass, shadow, ink, edge, edgeWidth, edgeStyle,
    radius, renderStyle, padding, font, outline, outlineOffset, opacity,
    { the window-only switches a TTyForm reads (background-under-titlebar, window-shadow,
      window-frame) }
    window);
  TFeatures = set of TFeature;

function FeaturesFor(const AKey: string; ATarget: TPersistent): TFeatures;
const
  Fill = [solid, imageFill];
  Frame = Fill + [glass, shadow, edge, edgeWidth, edgeStyle, radius, renderStyle,
    outline, outlineOffset, opacity];
  Text = [ink, font];
begin
  { Ribbon pages share the ribbon's theme key but paint only the page ground. }
  if ATarget is TTyCustomRibbonPage then Exit(Fill + [glass]);
  case AKey of
    'TyNavigationView', 'TyControlListButton', 'TyRichEdit', 'TyTerminal',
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
    'TyControlList', 'TyColorPalette', 'TyRichEditRuler', 'TyToolWindowBar',
    'TyRangeTrackBar', 'TyMultiTrackBar', 'TyGradientTrackBar',
    'TyGrid', 'TyListView', 'TyListGroupPanel', 'TySegmented', 'TyCalendar',
    'TyHeaderControl', 'TyTitleBar', 'TyToggleSwitch', 'TyChart', 'TyLevelMeter',
    'TyProgressBar', 'TyGauge', 'TyPageControl', 'TyRibbon':
      Result := Frame + Text;
    'TyScrollBar', 'TyImage', 'TyUpDown', 'TySizeBox', 'TySplitter',
    'TySparkline', 'TyCaptionButton', 'TyRibbonGallery':
      Result := Frame + [ink];
    'TyDBNavigator': Result := Frame + [padding];
    'TyAccordion', 'TyFrame', 'TyExPanelActions', 'TyPageScroller', 'TySplitView',
    'TyToolWindow', 'TyToolWindowActions', 'TyDBCtrlGrid', 'TyDBCtrlGridPanel',
    'TyActivityBar', 'TyGridPanelCell', 'TyImageView', 'TyRibbonQuickAccess', 'TyTabSheet':
      Result := Frame;
    'TyTabSet': Result := Text + [edge, edgeWidth, glass, opacity];
    'TyShadowLabel', 'TyGlowLabel', 'TyLinkLabel': Result := Text + [opacity, padding];
    'TyDivider': Result := Text + [opacity, padding, edge];
    'TyBadge': Result := Fill + Text + [padding, opacity];
    'TyCharImage', 'TyAnalogClock': Result := [ink, opacity];
    'TyShape', 'TyStarShape', 'TyArrow': Result := [solid, edge, edgeWidth];
    'TyBevel': Result := [solid, edge, ink];
    'TyButtonGroup': Result := Fill + Text + [padding, glass, edge, edgeWidth, radius, opacity];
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
    { #570: any background, the themed frame stroke (colour, width, radius; no style), the
      window switches, and `color`: the form does not theme its Font.Color, but DarkStyle
      (tyControls.WindowEffects) reads it for the window's light / dark appearance when the
      background is a picture or absent. }
    'TyForm': Result := Fill + [edge, edgeWidth, radius, ink, window];
    { #574: the bubble's fill (the arrow is its solid colour carried out), border colour / width
      and radius (TyBorderVisible only knows border-style none, the stroke has no style),
      padding, opacity; color and font-* style the title. No shadow, glass or outline. }
    'TyPopover': Result := Fill + Text + [edge, edgeWidth, radius, padding, opacity];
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
    'background-under-titlebar', 'window-shadow', 'window-frame':
      Result := window in AFeatures;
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
       (name <> '--grid-comment-mark-size') and (name <> '--grid-group-panel-bg') and
       (name <> '--grid-group-panel-color') and (Pos('--grid-group-chip-', name) <> 1) then
      ANames.Add(name);
  ANames.AddStrings(['--grid-group-panel-height', '--grid-group-panel-marker-color',
    '--grid-tree-buttons', '--treeview-icon-gap', '--treeview-lines-color']);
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
  if (ATarget is TTyCustomControl) or (ATarget is TTyGraphicControl) then
    ANames.Add('--over-parent-chrome');
  { Some descendants share the base key but read additional tokens. }
  if AKey = 'TyToolSeparator' then Exit;
  if ATarget is TTyCustomButton then
    ANames.AddStrings(['--commandlink-caption-grow', '--commandlink-glyph-gap',
      '--commandlink-glyph-size', '--commandlink-note-color', '--commandlink-note-gap']);
  if ATarget is TTyGlyphButtonBase then
    ANames.AddStrings(['--colorbar-height', '--colorbar-gap']);
  if ATarget is TTyCustomToolButton then
    ANames.AddStrings(['--toolbar-drop-arrow-width', '--toolbar-indeterminate-opacity',
      '--toolbar-marked-background']);
  { By class, as the pages of a ribbon share its key and have no tabs of their own. }
  if ATarget is TTyCustomTabStrip then
    ANames.AddStrings(['--tab-close-show', '--tab-close-size', '--tab-close-radius',
      '--tab-close-color', '--tab-close-background', '--tab-close-hover-color',
      '--tab-close-hover-background', '--glyph-tab-close', '--muted', '--tab-button-size',
      '--tab-button-width', '--tab-line-color', '--tab-line-edge', '--tab-line-size',
      '--tab-max-width', '--tab-min-width', '--tab-modified-dot-size',
      '--tab-preview-font-style', '--tab-width']);
  if ATarget is TTyCustomListBox then
    ANames.Add('--surface');
  if ATarget is TTyCustomCheckListBox then
    ANames.AddStrings(['--checklist-header-background', '--checklist-header-color']);
  if (ATarget is TTyCustomCheckListBox) or (ATarget is TTyCustomCheckComboBox) then
    ANames.Add('--checkbox-size');
  { the scroll bar, and whatever has bars of its own: they ask the control they are part of }
  if (AKey = 'TyScrollBar') or (AKey = 'TyButtonGroup') or (AKey = 'TyDBCtrlGrid')
     or Supports(ATarget, ITyScrollBarFrameHost) then
    ANames.Add(TyScrollBarArrowVar);
  if (AKey = 'TyTreeView') or (AKey = 'TyListView') or (AKey = 'TyGrid') then
    ANames.AddStrings(['--sort-glyph', '--sort-glyph-color', '--sort-glyph-size']);
  case AKey of
    'TyTitleBar': ANames.AddStrings(['--titlebar-button-icon-size', '--titlebar-caption']);
    'TyMemo': ANames.Add('--memo-tab-size');
    'TyScrollBox': ANames.Add('--scrollbox-bars');
    'TyToolBar': ANames.AddStrings(['--toolbar-icon-size', '--toolbar-display']);
    'TyStatusBar': ANames.Add('--statusbar-control-gap');
    'TyAccordion': ANames.AddStrings(['--accordion-min-body-height', '--accordion-spacing',
      '--accordion-splitter-size']);
    'TyActivityIndicator': ANames.Add('--activity-indicator-color');
    'TyAlert': ANames.Add('--alert-action-gap');
    'TyButtonGroup': ANames.AddStrings(['--accent', '--buttongroup-gap', '--buttongroup-icon-gap',
      '--buttongroup-icon-size', '--buttongroup-insert-width']);
    'TyColorGrid': ANames.AddStrings(['--accent', '--surface', '--focus-ring']);
    'TyColorPalette':
      ANames.AddStrings(['--accent', '--surface', '--focus-ring', '--surface-hover',
        '--colorpalette-caption-weight', '--colorpalette-gap', '--colorpalette-padding',
        '--colorpalette-row-height', '--colorpalette-section-gap', '--colorpalette-swatch-size']);
    'TyControlList':
      ANames.AddStrings(['--controllist-item-color', '--controllist-focused-alpha',
        '--controllist-focused-color', '--controllist-focused-ink', '--controllist-hot-alpha',
        '--controllist-hot-color', '--controllist-hot-ink', '--controllist-selected-alpha',
        '--controllist-selected-color', '--controllist-selected-ink']);
    'TyCoolBar': ANames.AddStrings(['--coolbar-chevron-size', '--coolbar-icon-gap', '--coolbar-icon-size']);
    'TyDBCtrlGrid': ANames.AddStrings(['--dbctrlgrid-selected-bg', '--scrollbar-size']);
    'TyExPanel': ANames.AddStrings(['--expander-icon-gap', '--expander-icon-size']);
    'TyExPanelActions': ANames.AddStrings(['--expander-actions-gap', '--expander-actions-pad']);
    'TyHeaderControl':
      ANames.AddStrings(['--accent', '--checkbox-gap', '--checkbox-size',
        '--headercontrol-icon-gap', '--headercontrol-icon-size']);
    'TyNavigationView':
      ANames.AddStrings(['--navview-icon-gap', '--navview-icon-size', '--navview-indicator-height',
        '--navview-indicator-width', '--navview-item-height', '--navview-item-spacing',
        '--navview-scroll-button-height', '--navview-selection-style']);
    'TyPageScroller': ANames.AddStrings(['--pagescroller-button-size', '--pagescroller-step']);
    'TyProgressBar': ANames.AddStrings(['--progress-error', '--progress-paused']);
    'TyRichEdit':
      ANames.AddStrings(['--accent', '--border', '--danger', '--on-surface', '--scrollbar-size',
        '--selection', '--surface', '--surface-sunk', '--paper', '--paper-ink', '--paper-link',
        '--paper-selection', '--richedit-colors', '--richedit-spelling']);
    'TyShape': ANames.AddStrings(['--shape-pen-style', '--shape-brush-style',
      '--shape-hatch-size', '--shape-hatch-width']);
    'TySplitView': ANames.Add('--splitview-animation-duration');
    'TyValueListEditor': ANames.AddStrings(['--grid-header-padding-end', '--grid-header-padding-start']);
    'TyTrackBar', 'TyRangeTrackBar', 'TyMultiTrackBar', 'TyGradientTrackBar':
      begin
        ANames.AddStrings(['--track-thickness', '--track-thumb-length', '--track-thumb-radius',
          '--track-thumb-thickness', '--track-tip-gap']);
        if AKey <> 'TyTrackBar' then ANames.Add('--track-remove-distance');
      end;
    'TyListGroupPanel':
      ANames.AddStrings(['--listgroup-header-height', '--listgroup-item-height',
        '--listgroup-separator-height', '--listgroup-item-indent', '--listgroup-item-inset',
        '--tool-rule-alpha', '--accent', '--listgroup-insert-width']);
    'TyListView':
      ANames.AddStrings(['--listview-cell-padding', '--listview-check-size',
        '--listview-group-header-height', '--listview-header-icon-gap',
        '--listview-header-icon-size', '--listview-hgap', '--listview-icon-gap',
        '--listview-icon-label-width', '--listview-label-height', '--listview-large-icon-size',
        '--listview-small-icon-size', '--listview-small-label-width', '--listview-text-margin',
        '--listview-tile-label-width', '--listview-vgap', '--row-height', '--scrollbar-size',
        '--listview-group-footer-height', '--listview-group-image-size', '--listview-state-icon-size']);
    'TyTreeView':
      ANames.AddStrings(['--treeview-margin', '--treeview-icon-gap', '--treeview-lines',
        '--treeview-lines-color', '--treeview-lines-style', '--treeview-expander']);
    'TyGrid': AddGridTokens(ANames);
    { what TTyCustomPopover.StyleMetric is asked for: a '--' line in its override wins }
    'TyPopover':
      ANames.AddStrings([TyPopoverArrowSizeVar, TyPopoverOffsetVar, TyPopoverTitleGapVar,
        TyPopoverMoveDistanceVar, TyPopoverShowDurationVar, TyPopoverHideDurationVar]);
  end;
end;

function TyDesignStyleTarget(ATarget: TPersistent; out AKey: string;
  out AController: TTyCustomStyleController): Boolean;
var
  styleable: ITyStyleable;
begin
  AKey := '';
  AController := nil;
  Result := True;
  if Supports(ATarget, ITyStyleable, styleable) then
  begin
    AKey := styleable.GetStyleTypeKey;
    AController := TyEffectiveController(ATarget);
  end
  else if ATarget is TTyCustomPopover then   { any popover, a third party's too }
  begin
    { Its own title key (TyPopoverTitle) is resolved with the SAME StyleClass and takes the
      override's text properties, so the body key stands for both. }
    AKey := TTyCustomPopover.StyleTypeKey;
    AController := TTyCustomPopover(ATarget).Controller;
  end
  else
    Result := False;
end;

function TyDesignController(ATarget: TPersistent): TTyCustomStyleController;
var key: string;
begin
  if not TyDesignStyleTarget(ATarget, key, Result) then Result := nil;
  if Result = nil then Result := TyDefaultController;
end;

function TyOverrideCurrentValue(AController: TTyCustomStyleController;
  const AKey, AProp: string): string;
begin
  Result := '';
  if (AController <> nil) and (AKey <> '') then
    try
      Result := TyCssPropertyDefault(AProp, AController.Model.ResolveStyle(AKey, '', []));
    except
      Result := '';   { a control that dislikes being resolved at design time falls back to a hint }
    end;
end;

function TyOverrideReference(ATarget: TPersistent): TTyOverrideReference;
var
  ctrl: TTyCustomStyleController;
  features: TFeatures;
  names: TStringList;
  name, key, baseKey: string;
  chain: TStringArray;
begin
  Result := Default(TTyOverrideReference);
  Result.SelectorMode := ATarget is TTyCustomStyleController;
  if not Result.SelectorMode and TyDesignStyleTarget(ATarget, key, ctrl) then
    Result.TypeKey := key;
  { Keep the original key for resolving property defaults. A data-aware
    descendant or a registered package can inherit the base reference. }
  chain := TyTypeKeyChain(Result.TypeKey);
  features := [];
  baseKey := '';
  for key in chain do
  begin
    features := FeaturesFor(key, ATarget);
    if features <> [] then
    begin
      baseKey := key;
      Break;
    end;
  end;
  names := TStringList.Create;
  try
    { A stylesheet or an unknown third-party key keeps the full catalogue. }
    for name in TyKnownStyleProps do
      if (features = []) or Offers(name, features) then names.Add(name);
    Result.Properties := names.ToStringArray;
    names.Clear;
    if features = [] then
      names.AddStrings(TyCatalogAllTokens)
    else
    begin
      names.Sorted := True;
      names.Duplicates := dupIgnore;
      AddLocalTokens(baseKey, ATarget, names);
      for key in chain do
        case key of
          'TyStackPanel': names.Add('--stackpanel-spacing');
          'TyFlowPanel': names.Add('--flowpanel-spacing');
          'TyDBLookupListBox': names.Add('--grid-line-color');
        end;
    end;
    Result.Tokens := names.ToStringArray;
  finally
    names.Free;
  end;
end;

end.
