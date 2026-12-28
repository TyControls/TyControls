# TTyTabSet

[中文](tabset.md)

`TTyTabSet` draws a row or column of tabs. Use `OnChange` to show the content for the current `TabIndex`. A value of `-1` means no tab is current. For a control that hosts its own pages, see [TTyPageControl](pagecontrol.md).

## Editing individual tabs

Open `TabItems` in the Object Inspector and select an item. Each `TTyTabItem` stores a caption, image, hint, width and per-tab settings. `Tabs` provides a `TStrings` view of the same items, so the index returned by `Tabs.Add` also works with `TabItems`.

```pascal
uses tyControls.TabSet;

procedure TMainForm.AddReportsTab;
var
  i: Integer;
begin
  i := Bar.Tabs.Add('&Reports');
  Bar.TabItems[i].Hint := 'Available after loading the report data';
  Bar.TabItems[i].Enabled := False;
end;
```

To make the tab available later, set its `Enabled` property to `True`. This leaves the current selection unchanged.

| Property | Default | Effect when set to `False` |
|---|---|---|
| `Visible` | `True` | Hides the tab and frees its space at run time. |
| `Enabled` | `True` | Keeps the tab, its hint and its place in the all-tabs menu. Disables interaction with that tab. |
| `Closable` | `True` | Removes the close button for this tab when `TabsClosable` is on. |

Caption-only forms still save `Tabs.Strings`. Disabling even one tab makes the form save the `TabItems` collection, including `Enabled = False`. An item with no saved `Enabled` value loads as enabled. Moving a tab or editing its caption through `Tabs` preserves its settings.

## Selection and input

Disabling the current tab selects the next visible, enabled tab. If there is none, the strip searches backward, then sets `TabIndex` to `-1` if no tab is available. This repair raises `OnChange` and bypasses the `OnChanging` veto. When reading `Tabs[TabIndex]` in a handler, check for `-1` first.

Disabled tabs ignore clicks, drags, the pin and close buttons, and middle-click close. Arrow keys, Home, End, Ctrl+Tab, Ctrl+PageUp, Ctrl+PageDown and Alt mnemonics skip them. Assigning their index to `TabIndex` has no effect.

With `MultiSelect` on, Ctrl+click toggles an additional selection. Disabling an item removes it from the selection. `Selected[I]`, `SelectAll` and `SelCount` exclude disabled and hidden tabs.

## Appearance

Use `TyTab:disabled` in the theme to style a disabled item. When normal and disabled text colors match, the strip uses the theme's `--muted` color. The icon is dimmed. The tab retains its width and the space for its close button or pin.

```css
TyTab:disabled { color: var(--muted); }
```

The current tab has a background of its own (`--tab-active-bg`) and a line in the accent colour along its outer edge. `--tab-line-size`, `--tab-line-color` and `--tab-line-edge` (`outer` or `page`) change the line, in the theme's `:root` or in the `StyleOverride` of one strip; a size of `0px` takes it away. The line is part of the tab's background: with `OnDrawTab` it is the handler's to draw, with `OnDrawTabContent` the strip draws it. See [§3.19 of the tycss reference](../tycss-reference.en.md#319-the-current-tab-and-its-line), also for the look before 4.0.

When the whole strip is disabled, the `opacity` of `TyTabSet:disabled` fades it as a whole, once: a tab that is disabled as well is no paler than the others, and an icon is dimmed with it and not once more: the paired or grey picture of its image list is used, its `DisabledOpacity` is not. Tabs drawn with `DefaultDrawTab` fade with the strip.

`OnDrawTab` and `OnDrawTabContent` receive `tdsDisabled` for a disabled item and when the entire strip or a parent is disabled. Use `TabItems[I].Enabled` to inspect the item's own setting.
