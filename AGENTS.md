# Instructions for coding agents

TyControls is a cross-platform, themeable control library for Lazarus / Free Pascal.

**Read [CONTRIBUTING.en.md](CONTRIBUTING.en.md) in full before you change anything.** Its rules
apply to you as they do to everyone else, and they are not repeated here in full. This page lists
the ones agents most often miss and what applies to agents only. If the two ever disagree,
CONTRIBUTING wins.

## Before you start

- Find or open the GitHub issue for any change users can notice. If you can't open issues, write
  the text in English and Chinese and ask the person you work for to post it.
- This is `3.0-fixes`, the maintenance branch of the 3.0 long-term support release. It takes bug
  fixes for 3.0.x, and they come from `main`, the 4.0 line: a bug is fixed there first, and the
  fix is cherry-picked here when 3.0 has the same bug. Only a bug that `main` no longer has is
  fixed here directly. Features and everything else stay on `main`. Changes move between the two
  by cherry-pick only.
- This branch promises 3.x compatibility: read "Versions and support" in CONTRIBUTING before
  touching a public API or a published property. It gets no new published properties: if a fix has
  to give users something to adjust, make it a theme token.
- A commit from `main` usually needs adapting. Most controls are a single class here (`TTyMemo`,
  where `main` has `TTyCustomMemo` and `TTyMemo`), and the examples are directly under `examples/`.

## While you work

- Make the change that was asked for. Report other problems you notice instead of fixing them in
  the same commit. That includes a bug in a control that an example reveals: don't work around it.
- Files use LF line endings, on Windows too. Make sure your tools don't write CRLF. A diff that
  touches every line of a file is a mistake.
- No `{$IFDEF LCL...}` or operating system calls in control units: go through
  `source/tyControls.PlatformWS.pas`, as CONTRIBUTING describes. Some older code doesn't; don't
  copy it.
- A new theme token or style key also goes in the theme reference and in the list behind the
  `StyleOverride` editor, `designtime/tyControls.Design.Css.Reference.pas`.
- Design the forms of the examples in their `.lfm`. Don't build the user interface in code.
- Don't edit generated files by hand. The header says which script writes them.
- Write code, comments and commit messages in English.
- A bug fix needs a test that fails without the fix. Run it once without the fix and see it fail.
- If a test that was already there goes red, find out why. Don't change what it expects, skip it or
  delete it just to make it pass. If it pinned the very bug you are fixing, change it and say so.
- Check that what you added is reachable: something other than its test has to call it, and an
  option has to change what the control does.
- Look at what you changed on screen, or at a rendered image of it: light and dark, 100% and 150%,
  Chinese and English.
- Remove debug output, probe programs and code that is no longer used. Keep your plans and design
  notes out of the repository.
- Don't undo changes you didn't make. A form file edited in the designer is somebody's work.

## Build and test

Install BGRABitmap first ([docs/getting-started.en.md](docs/getting-started.en.md)), then:

```
lazbuild tests/tytests.lpi
lazbuild tycontrols_dt.lpk              # if you changed designtime/; the tests don't compile it
tests/tytests --suite=TMyTest --format=plain
tests/tytests --all --format=plain
```

Run single suites while you work and the full run before you hand over; it can take half an hour.
Check that the build succeeded before you run the tests: after a failed build the old executable
is still there and will happily pass.

If you changed an example, or something it uses, build that example and run it yourself.

## Committing

- One commit per fix or feature: `type(scope): summary`, then why, then `Fixes #N` on its own line.
- Credit yourself in a trailer: `Co-Authored-By: <agent name> <email>`.
- Leave CHANGELOG alone; it is written at release time.
- Don't push to this repository, merge, tag or publish a release unless the person you work for
  told you to for this very change. A finished task is not permission to push.

## Handing over

Say what you changed, which tests you ran and their result, and what you did not check, such as
platforms, widgetsets or Lazarus versions you could not build on. Report a failing test as failing.
Point out anything that changes existing behavior, even when the issue asked for it. Say what you
adapted in a commit taken from `main`. For a bug fixed here directly, say how you know that
`main` no longer has it.
