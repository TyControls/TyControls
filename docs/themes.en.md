# Built-in themes

> 中文版见 [themes.md](themes.md)。

TyControls includes **17 built-in themes**. You can switch between them by name without distributing any `.tycss` files. The repository also includes optional color palettes you can load from disk.

## Usage

```pascal
uses tyControls.Controller, tyControls.BuiltinThemes;

TyRegisterBuiltinThemes;   // Call once at startup
Controller.ThemeName := 'fluent';
Controller.Follow := tfManual;
Controller.Mode := 'dark';
```

Choose a theme with `ThemeName` and set its appearance with `Follow` and `Mode`. The `classic` theme keeps its original light colors in both modes.

| Want | Set |
|------|------|
| Light | `Follow := tfManual; Mode := 'light'` |
| Dark | `Follow := tfManual; Mode := 'dark'` |
| Follow the OS | `Follow := tfFollowSystem` (the OS decides light/dark; the `system` theme follows the OS accent color too) |

Following the system appearance works on Windows, macOS, Qt5, and Qt6. For GTK2 and GTK3, see [known issues](known-issues.en.md).

Switching themes preserves the current `Mode`.

## Built-in themes

`TyBuiltinThemeNames` returns `default` (the neutral base), `system` (the system accent color), and the 15 themes in [themes/builtin/](../themes/builtin/).

`adwaita` · `aero` · `antdesign` · `bootstrap` · `breeze` · `classic` · `fluent` · `macos` · `material3` · `office` · `showcase` · `ubuntu` · `win10` · `win11` · `xp`

A button's `ghost` variant means the same in every built-in theme: no background, border, bevel or shadow at rest and when disabled, shown only when hovered or pressed. A tool bar's command buttons are ghost buttons. The `bootstrap` theme also has an `outline` variant, the outlined button with blue text and a blue border.

## Optional color palettes

The 10 files in [themes/palettes/](../themes/palettes/) import [auto.tycss](../themes/auto.tycss) and override five colors for each mode. Distribute the palettes you use with `auto.tycss`, keeping the same directory structure.

`catppuccin` · `dracula` · `github` · `gruvbox` · `material` · `monokai` · `nord` · `one` · `solarized` · `tokyonight`

Add `tyControls.ThemeRegistry` to `uses`. From the project root, register the files by name and select a palette as follows.

```pascal
TyRegisterThemeDir('themes/palettes');
Controller.ThemeName := 'dracula';
```

With thanks to One/Atom, Dracula and Alucard, Nord, Solarized, Gruvbox, GitHub Primer, Catppuccin Latte and Mocha, Tokyo Night Day and Night, Monokai Pro, and Material for the color values.

## The dark-mode contract for structural skins

Structural skins (`themes/builtin/*.tycss`: aero / classic / xp / win11 / …) only override the typeKeys they declare; every other control falls back to the base layer, whose three seeds (`--surface` / `--on-surface` / `--border`) always switch with `Mode`. A skin's `@mode dark` block therefore has exactly two legal shapes:

1. **A real dark palette** — the skin's own keys go dark along with the base fallback, forming one consistently dark window (aero does this: the deep blue-black glass of Win7's dark colorization);
2. **A whole-window no-op** — a skin with no concept of dark (classic / Win95) must pin the base's three seeds back to their light values in `@mode dark`, so fallback controls stay light too. Copying only the skin's own light palette is not enough: that renders a half-dark window (light skin keys over dark fallback surfaces).

The no-op must cover the whole window, **including `--border`** — pinning only `--surface` and `--on-surface` leaves fallback borders and scrollbar thumbs resolving to the base's dark values, drawing near-black hairlines on light chrome.

These contracts are enforced by tests: `test.modecoherence.pas` resolves representative surfaces for every built-in theme in both modes and asserts consistent lightness plus readable ink (luma difference ≥ 60); `TestNoOpDarkThemesAreModeInvariant` requires a declared-no-op dark side to be byte-identical to light across background, border, and text; and `TestFallbackSurfacesStayInTheSkinsOwnHueFamily` catches a skin whose dark palette forgets to pin `--surface`, leaving neutral-gray fallback surfaces next to the skin's own tinted ones. Borrowed typeKeys (TyCoolBar/TyControlBar → TyPanel, TyListView → TyTreeView, …) are pinned to resolve identically to their donors in every stock theme; intentional divergence must be registered (with a reason) in the `ALIAS_EXEMPTIONS` table in `tests/test.themes.pas`.

## Custom themes

```pascal
// Load a .tycss file directly:
Controller.ThemeFile := 'themes/my.tycss';

// Or register by name first (handy for a theme dropdown):
TyRegisterThemeFile('mine', 'themes/my.tycss');
Controller.ThemeName := 'mine';

// A CSS string works too (no file dependency):
TyRegisterThemeCss('inline', 'TyButton { background: #1E66F5; }');
Controller.ThemeName := 'inline';
```

`TyThemeNames` returns every registered theme name (file-backed and CSS-backed) — ready to fill a theme dropdown.

## The theme engine without the LCL

The theme engine — the `.tycss` lexer and parser, the style model, the theme registry and the built-in themes — depends on neither the LCL nor BGRABitmap, only on FPC's run-time library and FCL. A host of another kind (a browser through WebAssembly, say) can load themes and resolve styles with it and do the drawing itself.

There is no separate package and no compiler define: put `source` on the unit path and use only these units.

| For | Units |
|---|---|
| Types and constants | `tyControls.Types`, `tyControls.StrConsts`, `tyControls.FontUnits` |
| The `.tycss` language | `tyControls.Css.Tokens`, `Css.Lexer`, `Css.Parser`, `Css.Values`, `Css.Catalog`, `Css.AddOns`, `Css.Complete` |
| The style model | `tyControls.StyleModel`, `tyControls.DefaultTheme`, `tyControls.DensityPack` |
| Themes | `tyControls.ThemeRegistry`, `tyControls.BuiltinThemes`, `tyControls.BuiltinThemeData`, `tyControls.ThemeBundle`, `tyControls.ThemeLint` |
| The system's appearance | `tyControls.SystemTheme` |

```pascal
uses tyControls.Types, tyControls.StyleModel, tyControls.BuiltinThemes;

model := TTyStyleModel.Create;
model.LoadFromCss(TyBuiltinThemeCss('win11'));
model.SetMode('dark');
s := model.ResolveStyle('TyButton', 'primary', [tysHover]);   // what a control gets
```

**The system's appearance.** Light / dark detection on Windows and macOS does not go through the LCL and works as before. Everywhere else, light / dark and the accent are read from the host's palette: in an LCL program `tyControls.PlatformWS` supplies it (any Ty control brings that unit in), and a host of another kind assigns a function to `TyHostPaletteProbe`. With none assigned the answer is "unknown" and a theme stays in its default mode.

```pascal
function MyPalette(out AWindow, AWindowText, AHighlight: TTyColor): Boolean;
begin
  AWindow := TyRGB($20, $20, $20);       // a window's background
  AWindowText := TyRGB($F0, $F0, $F0);   // the text on it: lighter than the background means dark
  AHighlight := TyRGB($00, $78, $D7);    // the selection colour, taken as the accent
  Result := True;                        // False when the host cannot tell
end;

TyHostPaletteProbe := @MyPalette;
```

`tests/nolcl/tyenginecheck.lpi` is a small program with no package dependencies that loads every built-in theme and resolves styles; it is a starting point. Together with `tests/test.engine.nolcl.pas` it keeps the units above clear of the LCL.

> **Upgrading from 3.x:** `TyFontStylesOf` and `TyFontWeightWithStyle` speak of the LCL's `TFontStyles`, so they moved from `tyControls.Types` to `tyControls.Painter`. Code that calls them adds `tyControls.Painter` to its `uses`.

## Demo


The [classic demo](../examples/classic/demo/) lists the built-in themes and any extra themes found in the demo’s theme directory. Open a custom file, switch between light, dark, and system appearance, or try a theme at random.
