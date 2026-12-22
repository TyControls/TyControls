# Contributing

> 中文: [CONTRIBUTING.md](CONTRIBUTING.md)

Bug reports, suggestions and pull requests are all welcome. We track library features and bugs on [GitHub Issues](https://github.com/TyControls/TyControls/issues). Gitee hosts a mirror. The [website](https://tycontrols.github.io/) pages and build scripts live in a [separate repository](https://github.com/TyControls/tycontrols.github.io).

## Issue workflow

1. **Open an issue before starting work.** Every user-visible feature, behavior change or bug fix must have a GitHub issue before development begins. Search first. If an existing issue covers the same request or bug, add any details there to avoid duplicates.
2. **Write the issue body in both Chinese and English.** The title is in English. The body has the English text first, then a line with `---`, then the Chinese text; both cover the same points. For a problem reported elsewhere, such as on a forum, add the link and who reported it. For a feature, describe the use case and expected behavior. For a bug, include steps to reproduce, the actual result and the expected result.
3. **Close the issue automatically with the commit that completes the work.** Put `Fixes #N` on its own line in the commit body, replacing `N` with the issue number. [GitHub closes the issue automatically](https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue) when the commit is pushed or merged into the default branch, `main`. Verify that the issue closed after the push. A push to Gitee or a maintenance branch alone leaves the issue open. Keep the closing line when a fix is cherry-picked to another branch.

## Reporting a bug

Check the [known issues](docs/known-issues.en.md) first; the cause and a workaround may already be listed there.

Please include:

- TyControls, Lazarus and FPC versions
- Operating system and widgetset (win32 / gtk2 / gtk3 / qt5 / qt6 / cocoa); on Linux, whether it's X11 or Wayland
- Display scaling (100%, 150%, …) and the theme in use
- How to reproduce it: ideally a few lines changed in one of the `examples/`; otherwise a minimal project that compiles
- What you see and what you expected; a screenshot for anything visual

## Suggesting a feature

Have a look at the [roadmap](https://github.com/TyControls/TyControls/milestones) first; it may already be planned.

Tell us what you want to do with it rather than only the solution you have in mind. There is often a better fit for the same need.

TyControls is a general-purpose, cross-platform, multi-theme control library. The built-in skins exist to prove the theme system, not to replicate any one design system in full. These are out of scope:

- Docking layouts. For IDE-style UIs, use the tool-window workbench.
- Multiple windows (tearing panels off into separate windows).

## Roadmap and releases

Each version has a Milestone whose description says what the release is mainly about. Each major feature has a tracking issue you can subscribe to and discuss.

Versions are ordered, not dated. A finished Milestone doesn't mean an immediate release: a bug-fix release usually waits a while longer, until no new problem reports come in.

## Versions and support

Versions are `major.minor.patch`. Patch releases only fix bugs; minor releases add features but stay compatible, as described below.

**Support window**: the latest minor version gets fixes and releases. The one before it keeps getting fixes and releases too, until the next minor version after that ships; then it gets one last release and support ends. For example, the last 4.0.x comes out together with 4.2. Severe problems are exempt from this.

**Long-term support**: 3.0 is a long-term support release. It keeps getting fixes and releases until 2027-09-30, one year after 3.0.0, while new work goes into 4.x.

**Compatibility**: within a major version (all of 3.x, say), a minor release guarantees that:

- Public API is neither removed nor changed in signature. Anything on its way out is marked `deprecated` first and only removed in the next major version.
- Properties stored in form files (`.lfm`) are neither removed nor renamed, and their default values don't change.
- Existing `.tycss` files keep working: token names and syntax are only ever added to.
- The minimum requirements don't go up: Lazarus 3.0, FPC 3.2.2. The one exception is GTK3, which needs Lazarus 5.0 from 3.0.6 on: the GTK3 backend of older LCL versions is not fit for use, and the library cannot make up for it.
- Controls keep their default sizes, padding and `AutoSize` results, so upgrading doesn't shift your layout. Colors in the built-in themes may be fine-tuned.

Fixing a bug doesn't count as breaking compatibility, even if some code relied on the old, wrong behavior.

So when you hit a problem, upgrading to the latest minor version gets you the fix.

## Pull requests

Read the [development conventions](#development-conventions) first. Follow the [issue workflow](#issue-workflow) for user-visible changes. For other substantial changes, discuss the approach in a new or existing issue before starting.

**Branches**: everything is based on `main`, bug fixes included. When a released version has the same bug, the maintainer cherry-picks the fix from `main` to its maintenance branch, `major.minor-fixes` (`3.0-fixes` for 3.0.x). Only a bug that `main` no longer has is fixed on a maintenance branch directly: the newest one that still has it. Maintenance branches are never merged with any other branch. Larger features are built on a feature branch and merged back into `main`.

**Build and test**:

```
lazbuild tests/tytests.lpi
tests/tytests --all --format=plain
```

The test program doesn't compile the design-time package. If you changed `designtime/`, run `lazbuild tycontrols_dt.lpk` as well.

Bug fixes should come with a test that fails without the fix. Replace `--all` with `--suite=TestClassName` to run a single test class; each class must give the same result on its own as in the full run.

In the PR, say which systems, widgetsets and Lazarus versions you tried, and which you didn't.

Write **commit messages** in English. Use `type(scope): summary` for the subject, for example `fix(grid): header loses focus after sort`. If the work spans several commits, you can use `Refs #N` in intermediate commits. Put `Fixes #N` in the body of the commit that completes the feature or fix.

## Development conventions

### Control design

- Behavior, property names and events follow the matching LCL control, or Delphi's VCL where the LCL has none. Where a platform has its own convention, follow the platform.
- Whatever a property can express is a `published` property, so that people set it in the Object Inspector instead of writing code. Collections such as items, groups and pages can be edited at design time. This applies to `main` only: maintenance branches get no new `published` properties.
- A property or option has to work. If it does nothing in some situation, that is a bug.
- In a new numeric property, `-1` means "not set, follow the theme" and `0` means zero.
- Leave users room to adjust things. Appearance comes from tokens they can change in a theme or in a control's `StyleOverride`; what the built-in features don't cover can be added through events or virtual methods, without editing the library. The user's event runs before the built-in behavior and can stop it.
- The same element looks the same in every control: drop-down arrows, expanders, the padding of input fields.
- Child controls must not cover their container's border or separators. Fix that in the container, not by resizing the child.
- The scroll bars inside a control never take the focus; the control handles scrolling by keyboard. When a dialog opens, the focus is on its main input control.
- Users' text is kept as it is: loading and then saving without changes gives the same bytes. Input with a fixed format, such as masks and numbers, is excluded.
- No native LCL controls (`TEdit`, `TButton`, …) inside owner-drawn UI.
- A new control is split from the start: `TTyCustomXxx` holds the implementation, `TTyXxx` is just a `published` section (see [docs/subclassing.en.md](docs/subclassing.en.md)). A control that is not split goes in `CNotSplit` in `tests/test.customclasses.pas` with its reason, or the tests fail. Add the split class to `CSplit` in the same file, then do two more steps and read each diff:
  - Run `python scripts/gen-mimic.py` to regenerate `tests/test.customclasses.mimic.pas` (the third-party mimics). The diff should only add the new class. The script copies each final class's *current* published section, so if lines change for any other class, that class's publish order was changed by accident; regenerating copies the wrong order, it doesn't fix it.
  - From `tests/`, run `TY_WRITE_FRESH_STREAMS=1 ./tytests --suite=TTyCustomClassesGuardTest.TestFreshFormFileTextUnchanged` (in PowerShell, set `$env:TY_WRITE_FRESH_STREAMS='1'` first) to add the new class to `tests/fixtures/customclasses/fresh-streams.txt`. The diff should only add the new class's section; a changed line under any other class means what a fresh instance of it writes to a form file has changed.

### Themes

- Visual values (colors, sizes, radii) come from theme tokens, never hard-coded.
- When you add a token or a style key (typeKey), update these two as well:
  - `docs/tycss-reference.en.md` and its Chinese version.
  - `designtime/tyControls.Design.Css.Reference.pas`, which tells the `StyleOverride` editor in the Object Inspector what the selected control can use. A token the control reads from its own `StyleOverride` (through `StyleMetric`, `StyleToken` or `StyleColor`) goes in `AddLocalTokens`; the properties a new style key uses go in `FeaturesFor`. If you leave one out, the token works but the editor never shows it.
- When you add or change a control's style, check every built-in theme in light and dark, and don't test the default theme only.
- Don't edit generated files by hand: change the source, run the script and commit both. For themes:
  - After changing `themes/light.tycss`, run `scripts/gen-defaulttheme.ps1` and `scripts/gen-tycss-catalog.ps1`.
  - After changing `themes/auto.tycss`, `themes/system.tycss` or `themes/builtin/`, run `scripts/gen-builtinthemes.ps1`.

### Platforms and dependencies

- Don't use LCL API newer than Lazarus 3.0; where you must, keep a path for older versions behind `LCL_FULLVERSION`. GTK3 is the exception: from 3.0.6 on it needs Lazarus 5.0, so `tyControls.Gtk3WS.pas` has no paths for older versions. Don't use API that newer Lazarus versions have removed either, such as Cocoa's `RectToCGRect` (use `CGRectMake`).
- Platform-specific code goes through the facade, `source/tyControls.PlatformWS.pas`:
  - A control unit only calls functions of the facade. It has no `{$IFDEF LCL...}` and doesn't use `tyControls.Win32WS`, `QtWS`, `Gtk2WS`, `Gtk3WS` or `CocoaWS` directly. If something is missing, add a function to the facade and implement it in that widgetset's unit; on other platforms the call does nothing.
  - A few control units still contain older conditional code, such as input method and window message handling. Don't take it as a precedent.
  - Code that touches window handles or window messages tests for the widgetset (`LCLWin32`), not the operating system (`WINDOWS`), because a Windows build can use Qt too. Use `WINDOWS` only for what depends on the system itself, such as drive letters and the registry.
  - A cache added for one platform takes memory on that platform only.
- A property that works on one platform only has the platform in its name.
- The code has to compile for 32 bits. `Integer` arithmetic that doesn't overflow on 64 bits can overflow there.
- No third-party run-time libraries. Port what you need to Pascal, or generate constant tables with a script. If there is really no way around a library, discuss it in an issue first.
- Don't copy code whose license doesn't allow it. For third-party code or assets, add the license to [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

### Packages, text and files

- Add runtime units, including those under `source/print/`, to `tycontrols.lpk`. Data-aware controls belong in `tycontrols_db.lpk`, and design-time units in `tycontrols_dt.lpk`. Keep the OPM template in sync with package dependencies.
- User-visible text goes in a `resourcestring`, with the zh_CN `.po` under `languages/` updated to match. `languages/tycontrols.strconsts.zh_CN.po` has two copies that must stay byte-for-byte identical, so overwrite them too: `examples/classic/richedit/languages/tycontrols.zh_CN.po` and `tools/themebuilder/languages/tycontrols.zh_CN.po`.
- Describe an incompatible change on `main` in its issue, and in a paragraph of the commit body that starts with `BREAKING:`: what stops compiling or loading, and what users have to change. The changelog is written from these.
- When behavior or an interface changes, update its documentation too. Platform limits that can't be solved yet go in the [known issues](docs/known-issues.en.md), not in the README.
- When a document has both a Chinese and an English version (`.en.md`), update both.
- Source code and documents use LF line endings, on Windows too; `.gitattributes` makes every checkout LF. The only exceptions are the ones listed there, such as `.ps1` files and test samples compared byte for byte. Scripts that generate files write LF as well.
- There are no GitHub Actions in the main repository. The workflows are in [TyControls/build-ci](https://github.com/TyControls/build-ci).

### Examples

- An example has two purposes: showing how to use a control, and showing what tests can't, such as focus and layout in a real window. Show what is characteristic of the control; there is no need to cover every property.
- The user interface of an example is designed in its `.lfm`: controls, layout and fixed properties belong in the form file and are not created or set in code, so that the form can be opened and edited in the designer. Code is for event handlers and for parts that depend on data. Every example has a title bar with a caption and can switch themes at runtime.
- Every example has its own icon. The theme selector must not cover the minimize, maximize and close buttons in the title bar.
- The English user interface must be fully visible, with no clipped text. English menus use `&File`, not `File(&F)`.
- Don't change the library just to make an example look right. If an example reveals a bug in a control, fix the control instead of working around it in the example.
- An example you changed has to open in the Lazarus designer, and you have to run it once: a form can fail to load even though the project compiles. `scripts/check-lfm-props.py` and `scripts/smoke-launch-examples.ps1` help with that.

### Tests

- Tests follow the real call path and check what the control does from the outside. Testing a function nobody calls doesn't show that a feature was never connected.
- Tests don't depend on the system language, the installed fonts or what other tests left behind.
- When an existing test goes red, first find out why it asks for what it does. If it pinned the very behavior you are fixing, you may change it; say so in the commit.
- Add a new stay-on-top popup window to `TPopupLevelTest` in `tests/test.popup.pas`.

- Otherwise, follow the code around you.

## Changelog

Each release's changes go in [CHANGELOG.en.md](CHANGELOG.en.md). It only records changes users can notice, each linked to its issue; docs, refactoring and tests are left out. Don't edit the changelog in a PR; it's written up at release time.

Entries are grouped as added, changed and fixed. Each one says in one sentence what it means for users, without internals or reasons.
