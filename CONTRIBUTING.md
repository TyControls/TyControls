# 参与贡献

> English: [CONTRIBUTING.en.md](CONTRIBUTING.en.md)

欢迎报告问题、提建议、提交代码。控件库的需求和 bug 统一在 [GitHub Issues](https://github.com/TyControls/TyControls/issues) 跟踪，Gitee 是镜像。[官网](https://tycontrols.github.io/)的页面和构建脚本在[独立仓库](https://github.com/TyControls/tycontrols.github.io)维护。

## Issue 流程

1. **先开 issue，再动手。** 每项用户能感知的新功能、行为变更或 bug 修复，都必须在开发前有对应的 GitHub issue。先搜索已有 issue，找到同一需求或问题时直接在原 issue 下补充说明，避免重复建单。
2. **同一条 issue 的正文必须同时提供中文和英文。** 两种语言应说明同一件事。功能需求写清使用场景和预期行为，bug 写清复现步骤、实际结果和预期结果。
3. **用完成该项工作的提交自动关闭 issue。** 在提交正文中单独写一行 `Fixes #N`，将 `N` 换成实际编号。提交推送或合并到 GitHub 默认分支 `main` 后，[GitHub 会自动关闭对应的 issue](https://docs.github.com/zh/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue)。推送后请核对关闭状态。仅推送到 Gitee 或维护分支不会触发关闭，从维护分支 cherry-pick 到 `main` 时请保留这一行。

## 报告 bug

先看一眼[已知问题](docs/known-issues.md),那里可能已经写了原因和绕开的办法。

提 issue 时请写上:

- TyControls、Lazarus、FPC 的版本
- 操作系统和 widgetset(win32 / gtk2 / gtk3 / qt5 / qt6 / cocoa);Linux 请注明是 X11 还是 Wayland
- 显示缩放比例(100%、150%……)和所用主题
- 怎么复现:最好是在 `examples/` 里某个示例上改几行就能看到;做不到的话,附一个能编译的最小工程
- 看到的和期望的;界面问题附截图

## 功能建议

先看[路线图](https://github.com/TyControls/TyControls/milestones),也许已经在计划里。

说清楚你要用它做什么,比直接给出方案更有用:同一个需求往往有更合适的做法。

TyControls 是跨平台、多主题的通用控件库,内置皮肤用来验证主题系统,不打算完整复刻某一套设计系统。以下功能明确不做:

- 停靠(docking)布局。IDE 类界面请用侧栏工作台。
- 多窗口(把面板拖出成独立窗口)。

## 路线图与发版

每个版本对应一个 Milestone,描述里写这一版主要解决什么;每个大功能有一个跟踪 issue,可以订阅、在下面讨论。

版本只排先后,不定日期。Milestone 做完也不一定马上发版:修复版通常会再等一段时间,确认没有新的问题反馈再发。

## 版本与维护

版本号是 `主版本.次版本.修订号`。修订版只修 bug;次版本加新功能,但保持兼容,见下文。

**维护周期**:最新发布的次版本持续修复和发版。上一个次版本也继续收到修复和发版,直到再下一个次版本发布时,发最后一版后停止维护:比如 4.2 发布时发最后一个 4.0.x。严重问题不受此限。

**长期支持**:3.0 是长期支持版本,3.0.0 发布后一年内(到 2027-09-30)持续修复和发版,新功能进 4.x。

**兼容承诺**:同一主版本内(比如整个 3.x),次版本保证:

- 公开 API 不删、不改签名;要淘汰的先标 `deprecated`,到下一个主版本才删。
- 窗体文件(`.lfm`)里的属性不删、不改名,默认值也不变。
- 老的 `.tycss` 照样能用:token 名和语法只增不删。
- 不提高最低要求:Lazarus 3.0、FPC 3.2.2。
- 控件的默认尺寸、内距和 `AutoSize` 的结果不变,升级不会让界面错位;内置主题的颜色可能微调。

修 bug 不算破坏兼容,哪怕有代码依赖了原来的错误行为。

所以遇到问题,升级到最新的次版本就能拿到修复。

## 提交代码

用户可感知的改动按上面的 [Issue 流程](#issue-流程)执行。其他较大的改动也请先在新建或已有的 issue 下讨论方案。

**分支**:修已发布版本的 bug,基于还有这个 bug 的最新发布版本的维护分支 `主版本.次版本-fixes`(比如 3.0.x 的 bug 基于 `3.0-fixes`);维护者会把修复 cherry-pick 到其他维护分支和 `main`,维护分支不与其他分支互相 merge。新功能和其他改动基于 `main`,较大的功能在特性分支上做完再 merge 回 `main`。

**编译和测试**:

```
lazbuild tests/tytests.lpi
tests/tytests --all --format=plain
```

修 bug 请附一个修复前会失败的测试。`--all` 换成 `--suite=测试类名` 可以只跑一个测试类；每个测试类单独跑和全量一起跑，结果必须一样。

提交 PR 时写明在哪些系统、widgetset 和 Lazarus 版本上试过，没试过的也说一声。

**几条硬规矩**:

- 颜色、尺寸、圆角等视觉值走主题 token,不写死在代码里。
- 新增 token 或样式键（typeKey）时，下面两处也要更新：
  - `docs/tycss-reference.md` 和英文版。
  - `designtime/tyControls.Design.Css.Reference.pas`。对象检查器的 `StyleOverride` 编辑器靠它列出当前控件能用的属性和 token。控件从自己的 `StyleOverride` 读取的 token（用 `StyleMetric`、`StyleToken`、`StyleColor` 读的）加进 `AddLocalTokens`，新样式键用到哪些属性写进 `FeaturesFor`。漏了的话，token 能用，编辑器里却看不到。
- 生成的文件不手改，改源文件再跑脚本，两边一起提交。主题相关的有三个：
  - 改 `themes/light.tycss`：跑 `scripts/gen-defaulttheme.ps1` 和 `scripts/gen-tycss-catalog.ps1`。
  - 改 `themes/auto.tycss`、`themes/system.tycss` 或 `themes/builtin/`：跑 `scripts/gen-builtinthemes.ps1`。
- 自绘界面里不用原生 LCL 控件(`TEdit`、`TButton` 等)。
- 运行期单元（含 `source/print/`）加入 `tycontrols.lpk`，数据感知控件加入 `tycontrols_db.lpk`，设计期单元加入 `tycontrols_dt.lpk`。修改包依赖时同步更新 OPM 模板。
- 新控件一开始就拆成两个类:`TTyCustomXxx` 放全部实现,`TTyXxx` 只有一段 `published`(做法见 [docs/subclassing.md](docs/subclassing.md))。不拆的要在 `tests/test.customclasses.pas` 的 `CNotSplit` 里写明理由,否则测试会红。拆好的类加进同一个文件的 `CSplit`,再做两步,各看一遍 diff:
  - 跑 `python scripts/gen-mimic.py`,重新生成 `tests/test.customclasses.mimic.pas`(第三方模拟子类)。diff 里只该多出新类。脚本照抄每个最终类**当前**的发布段,要是别的类也有行变了,说明那个类的发布顺序被意外改了——重新生成只会把错的顺序抄过去,不会让它变对。
  - 在 `tests/` 下跑 `TY_WRITE_FRESH_STREAMS=1 ./tytests --suite=TTyCustomClassesGuardTest.TestFreshFormFileTextUnchanged`(PowerShell 里先 `$env:TY_WRITE_FRESH_STREAMS='1'`),把新类写进 `tests/fixtures/customclasses/fresh-streams.txt`。diff 里只该多出新类那一段;别的类的行变了,就是那个类新实例写进窗体文件的东西变了。
- 用户可见的文字用 `resourcestring`,并同步更新 `languages/` 下的 zh_CN `.po`。`languages/tycontrols.strconsts.zh_CN.po` 有两份必须逐字节相同的副本，改了要一起覆盖：`examples/classic/richedit/languages/tycontrols.zh_CN.po` 和 `tools/themebuilder/languages/tycontrols.zh_CN.po`。
- 示例的界面画在 `.lfm` 里：控件、布局和固定的属性都放窗体文件，不在代码里创建和设置，这样才能用设计器打开修改。代码只写事件处理，以及要按数据动态生成的部分。每个示例都有带文字的标题栏，能在运行时换主题。
- 不用比 Lazarus 3.0 更新的 LCL API;必须用时,按 `LCL_FULLVERSION` 给旧版本留一条路。新版 Lazarus 已经删掉的也不要用，比如 Cocoa 的 `RectToCGRect`（改用 `CGRectMake`）。
- 平台相关的代码走 `source/tyControls.PlatformWS.pas` 这个门面：
  - 控件单元只调用门面里的函数，不写 `{$IFDEF LCL...}`，也不直接引用 `tyControls.Win32WS`、`QtWS`、`Gtk2WS`、`Gtk3WS`、`CocoaWS`。缺什么就在门面里加一个函数，实现放进对应 widgetset 的单元，其他平台上调用它没有效果。
  - 少数控件单元里还有旧的条件编译，比如输入法和窗口消息的处理，不要拿它们当先例。
  - 窗口句柄、窗口消息这类代码按 widgetset 判断（`LCLWin32`），不按操作系统判断（`WINDOWS`）：在 Windows 上也能用 Qt 编译。只和操作系统有关的才用 `WINDOWS`，比如盘符和注册表。
  - 只为某个平台加的缓存，只在那个平台上占内存。
- `main` 上的不兼容改动，在 issue 里说明，并在提交正文里用 `BREAKING:` 开头写一段：什么会编译不过或载入出错，使用者要怎么改。更新日志按这些整理。
- 文档有英文版（`.en.md`）的，中英文一起改。
- 源码和文档一律用 LF 换行，Windows 上也是，`.gitattributes` 会保证检出就是 LF。例外只有那里列出的几类，比如 `.ps1` 和逐字节比对的测试样本。脚本生成的文件也写 LF。
- 其余照周围代码的写法来。

**提交信息**用英文，标题采用 `类型(范围): 说明` 的格式，例如 `fix(grid): header loses focus after sort`。分多次提交时，中间提交可用 `Refs #N`，完成需求或修复的那次提交在正文中写 `Fixes #N`。

## 更新日志

每个版本的变化记在 [CHANGELOG.md](CHANGELOG.md)。只记用户能感受到的变化,每条都链接对应的 issue;文档、重构、测试这类改动不记。PR 里不用改 CHANGELOG,发版时统一整理。
