# 更新日志

本文件记录 **ty-controls** 的所有重要变更。项目采用 3 段式语义化版本号(`主版本.次版本.修订号`)。
所有控件均由 BGRABitmap 全自绘、由轻量 `.tycss` 文本主题统一着色 —— 在 Windows、Linux、macOS 上
像素级一致。

> English: [CHANGELOG.en.md](CHANGELOG.en.md).

## [4.0.0-alpha2] — 2026-12-24

4.0 的第二个预览版，主要是提速和修问题，也补了几处功能。这里只列和 4.0.0-alpha1 不一样的地方；从 3.x 升级的，还要看下面 4.0.0-alpha1 的「变更」。

### 试用之前

- 先备份工程。用 4.0 保存过的窗体，3.x 打不开。
- IDE 的包列表里版本显示为 3.99.2，About 对话框和每个组件的 `Version` 属性显示 4.0.0-alpha2。代码里判断版本用的 `TyFullVersion` 是 3990200。
- [发布页](https://github.com/TyControls/TyControls/releases)上有编好的示例程序和主题编辑器，Windows、Linux、macOS 都有，解开就能运行。
- Online Package Manager 里仍是 3.0.x。

### 变更

标 **不兼容** 的会让代码编译不过；其余的能照常编译，但表现和 alpha1 不同。

- **不兼容** GTK3 程序要用 Lazarus 5.0 或更新的版本编译，用旧版本会直接报错并说明原因。Windows、macOS、GTK2、Qt5、Qt6 仍是 Lazarus 3.0 起。([#640](https://github.com/TyControls/TyControls/issues/640)、[#641](https://github.com/TyControls/TyControls/issues/641))
- 图标按钮的图标和标题作为一个整体按 `Alignment` 放，默认居中，按钮再宽也不会隔得很开。要图标贴边的老样子，把新属性 `Margin` 设成 0。([#650](https://github.com/TyControls/TyControls/issues/650))
- 接了动作的图标按钮和快捷按钮，自己没设 `Images` 时显示动作的图像（取自动作列表的 `Images`），原来只有文字的按钮会多出图标。放在 `TTyToolBar` 上的按钮仍只用工具条的图像列表。([#649](https://github.com/TyControls/TyControls/issues/649))
- 动画默认跟随系统设置：系统里关了动画，或者远程桌面连接关了动画，控件就不播放动画。要一直播放，把控制器的 `AnimationMode` 设成 `tamAlways`。不播放动画时，`TTyPopover.OnHide`、`TTySplitView.OnOpened` 和 `OnClosed` 在 `Hide`、`Open`、`Close` 返回之前触发。([#657](https://github.com/TyControls/TyControls/issues/657))
- `TTyTreeView`、`TTyListView` 取文字、取图标和自绘的事件，只对这次要重画的行和列触发，不再每次对看得见的全部触发。`TTyToolWindowBar.OnBadgeDisplay` 也一样。([#654](https://github.com/TyControls/TyControls/issues/654))
- `TTyVirtualImageList` 用到哪个尺寸才生成哪个尺寸：`ResolutionCount`、`Resolutions`、`FindResolution` 只列出要过的尺寸。通过 `TCustomImageList` 变量用 `Resolution[]` 取还没要过的宽度，得到的是基准图拉伸的结果；改用 `ResolutionForPPI`，或者用 `TTyVirtualImageList` 变量。([#627](https://github.com/TyControls/TyControls/issues/627))
- 两个 `TTyPopover` 共用一个 `Content` 时，后一个弹出，前一个就收起。弹出期间换 `Content`，弹出框马上收起，`OnHide` 在赋值返回之前触发。([#664](https://github.com/TyControls/TyControls/issues/664)、[#665](https://github.com/TyControls/TyControls/issues/665))
- 点 `TTyToolWindowBar` 的图标不再把焦点放到图标条上，`TabStop` 是 True 时也一样。([#619](https://github.com/TyControls/TyControls/issues/619))
- 主题里设过 `--glyph-check`、`--glyph-radio` 的，菜单里的勾和圆点也跟着换。([#672](https://github.com/TyControls/TyControls/issues/672))
- 派生控件，Windows：指针或焦点进出一个装着别的控件的容器，背景没变时不再调用它的 `Invalidate`。靠覆写 `Invalidate` 感知这个变化的，改为覆写 `PointerStateChanged` 或 `InvalidateOwnSurface`。从面板、滚动框、页、网格面板这类控件派生，按指针状态画东西又没覆写 `Paint` 的，覆写 `LookIsItsStyle` 返回 False。([#624](https://github.com/TyControls/TyControls/issues/624))
- 派生控件，Windows：运行时画布是库自己的缓冲，只有这次要重画的那一块。不要设画布的视口原点，不要读剪裁区外的像素；在 `WndProc` 里等绘制消息处理完再画的内容，挪到 `Paint` 或 `OnPaint` 里。([#626](https://github.com/TyControls/TyControls/issues/626))
- 派生控件，Windows：控件里嵌着不是 LCL 控件的窗口、焦点在那个窗口上时，`Focused` 不再返回 True，要这个结果就覆写 `Focused`。([#626](https://github.com/TyControls/TyControls/issues/626))

### 新增

- `TTyStyleController.AnimationMode`：一处管所有控件的动画，跟随系统、一直播放或从不播放。([#657](https://github.com/TyControls/TyControls/issues/657))
- `TTyPopover.KeepContent`：两次弹出之间保留内容的窗口，再弹出更快；`Prepare` 在第一次弹出前先把窗口建好。([#658](https://github.com/TyControls/TyControls/issues/658))
- 图标按钮的 `Margin`：图标离边的距离，-1（默认）是和标题一起按 `Alignment` 放。([#650](https://github.com/TyControls/TyControls/issues/650))
- `TTyAlertAction.StyleClass`：横幅里的每个操作可以有自己的样式，内置主题带 `primary`，用来标出推荐的操作。([#617](https://github.com/TyControls/TyControls/issues/617))
- 按空格打开下拉列表：不能打字的组合框、`TTyCascader`、`TTyTreeSelect`。([#591](https://github.com/TyControls/TyControls/issues/591))
- `TTyScrollBar.SetPositionSnapped` 多了 `AWake` 参数，传 False 时只更新位置，不会让淡出的滚动条重新显示。([#613](https://github.com/TyControls/TyControls/issues/613))
- 写控件用的 `TTyPainter.Shows` 和 `TTyCustomControl.InvalidatePart`：只算、只重画露出来的那部分。([#654](https://github.com/TyControls/TyControls/issues/654))
- 主题编辑器的 Linux 包里有一个脚本，能把它加进系统的应用程序菜单；macOS 上的图标更清晰。([#587](https://github.com/TyControls/TyControls/issues/587))

### 性能

- 载入主题快了十几倍，几个控制器共用的内置主题只解析一次。([#623](https://github.com/TyControls/TyControls/issues/623)、[#660](https://github.com/TyControls/TyControls/issues/660))
- 程序启动更快：载入窗体时不再反复量标题，图像列表只生成用到的尺寸，图标第一次画出来也更快。([#627](https://github.com/TyControls/TyControls/issues/627)、[#659](https://github.com/TyControls/TyControls/issues/659))
- Windows 上控件重画更快：圆角、边框、图标和文字的开销都小了，被子控件完全盖住的容器不再画。([#626](https://github.com/TyControls/TyControls/issues/626)、[#651](https://github.com/TyControls/TyControls/issues/651)、[#652](https://github.com/TyControls/TyControls/issues/652)、[#653](https://github.com/TyControls/TyControls/issues/653)、[#662](https://github.com/TyControls/TyControls/issues/662))
- 拖大窗口更跟手。([#625](https://github.com/TyControls/TyControls/issues/625)、[#645](https://github.com/TyControls/TyControls/issues/645)、[#661](https://github.com/TyControls/TyControls/issues/661))
- 指针移进移出、切换页签、滚动时只重画变了的部分，不再连着里面的控件一起重画。([#620](https://github.com/TyControls/TyControls/issues/620)、[#624](https://github.com/TyControls/TyControls/issues/624))
- 树视图、列表视图、工具窗口栏和状态栏只重画变了的行、格子和面板。([#654](https://github.com/TyControls/TyControls/issues/654)、[#656](https://github.com/TyControls/TyControls/issues/656))
- 页签很多的页签条、菜单栏，重画和鼠标移动都快了；30 个页签重画一次原来要 0.4 秒左右。([#616](https://github.com/TyControls/TyControls/issues/616)、[#655](https://github.com/TyControls/TyControls/issues/655))
- 自动换行的 `TTyMemo` 放进长文本或编辑时不再卡顿；通过 `Lines` 往末尾加行，内容再多也不变慢。([#592](https://github.com/TyControls/TyControls/issues/592)、[#622](https://github.com/TyControls/TyControls/issues/622))
- 换主题时一个窗体只排一次版；`TTyImage` 不再每次重画都重新缩放图片。([#633](https://github.com/TyControls/TyControls/issues/633)、[#635](https://github.com/TyControls/TyControls/issues/635))

### 修复

- 内置主题里，按下的按钮（`Down`）和 `TTyButtonGroup` 选中的那一段，看上去和没按下一样。([#611](https://github.com/TyControls/TyControls/issues/611))
- 从子菜单打开模态窗口，关掉窗口时报访问冲突。([#612](https://github.com/TyControls/TyControls/issues/612))
- Windows：别的程序正占着剪贴板时，复制、剪切、粘贴不起作用，也没有提示。([#632](https://github.com/TyControls/TyControls/issues/632))
- Windows：通知卡片和组合框的建议列表一出现，开着的弹出框就关了。([#615](https://github.com/TyControls/TyControls/issues/615)、[#628](https://github.com/TyControls/TyControls/issues/628))
- 切到别的程序再回来，控件的焦点框没有跟着去掉或显示。([#630](https://github.com/TyControls/TyControls/issues/630))
- 开着中文输入法时，`TTyHotKey` 记不下单个字母。macOS 和 GTK3 上还没解决。([#614](https://github.com/TyControls/TyControls/issues/614))
- 样式表里不能写中文字体名；字体名加了引号就找不到字体；用 `LoadThemeCss` 载入开头带 BOM 的文本时报错。([#673](https://github.com/TyControls/TyControls/issues/673))
- 菜单行高时，勾被拉得又高又瘦。([#672](https://github.com/TyControls/TyControls/issues/672))
- 终端里的中文用另一种字体时位置偏低，下半截被切掉。([#671](https://github.com/TyControls/TyControls/issues/671))
- 表格里只差大小写的两段文字显示成一样的。([#663](https://github.com/TyControls/TyControls/issues/663))
- BMP 图片里和左下角像素同色的地方没画出来。([#648](https://github.com/TyControls/TyControls/issues/648))
- `TTyCheckListBox`、`TTyCheckComboBox` 的勾选框随行高变大，现在大小由 `--checkbox-size` 决定。([#590](https://github.com/TyControls/TyControls/issues/590))
- `TTyTrackBar`：拖动、按键、滚轮之后不触发 `OnEditingDone`；`StyleOverride` 里的 `--track-thickness` 不起作用；`AutoSize` 不跟随刻度文字、数值显示和主题。([#603](https://github.com/TyControls/TyControls/issues/603)、[#604](https://github.com/TyControls/TyControls/issues/604)、[#605](https://github.com/TyControls/TyControls/issues/605))
- 多滑块控件：按住鼠标期间由代码改的值也触发 `OnEditingDone`；在颜色对话框里选的颜色不触发；长宽相等时改 `Orientation`，大小不跟着变。([#608](https://github.com/TyControls/TyControls/issues/608)、[#609](https://github.com/TyControls/TyControls/issues/609)、[#610](https://github.com/TyControls/TyControls/issues/610))
- `TTyListView`：在 `OnEdited` 里增删项目，新名字写到了别的项目上；`TTyShellListView` 这时如果重新读过文件夹，会给磁盘上的另一个文件改名。([#606](https://github.com/TyControls/TyControls/issues/606)、[#607](https://github.com/TyControls/TyControls/issues/607))
- 组合框的 `Style` 设过 `csSimple` 再改回来，下拉列表拿不到焦点。([#631](https://github.com/TyControls/TyControls/issues/631))
- 工具窗口栏：点工具窗口的标题，焦点没有进到窗口里；从工具窗口回到栏上时，键盘停在旧的图标上。([#618](https://github.com/TyControls/TyControls/issues/618)、[#629](https://github.com/TyControls/TyControls/issues/629))
- `TTyExPanel` 标题操作区里没有底色的控件，四周露出主体的颜色。([#621](https://github.com/TyControls/TyControls/issues/621))
- `TTyToolBarEx` 的溢出按钮点开一次就可能消失，放不下的工具再也找不到；在溢出窗口里释放一个工具后，其余的工具执行了别的命令。([#668](https://github.com/TyControls/TyControls/issues/668)、[#670](https://github.com/TyControls/TyControls/issues/670))
- 窗体在缩放比例和主屏不同的显示器上时，弹出框、功能区的弹出页和工具条溢出窗口里的控件被多放大一次；最小化的功能区高度不对。([#666](https://github.com/TyControls/TyControls/issues/666)、[#667](https://github.com/TyControls/TyControls/issues/667)、[#669](https://github.com/TyControls/TyControls/issues/669))
- 滚动条淡出后，在程序自己画的控件上留下一条底色。([#643](https://github.com/TyControls/TyControls/issues/643))
- 用 TyControls Application 模板建的工程，在高分屏的 Windows 上是模糊的。已有的工程照[入门说明](docs/getting-started.md)打开 DPI 感知。([#644](https://github.com/TyControls/TyControls/issues/644))
- StyleOverride 编辑器里漏掉了功能区、列表框和勾选列表的几个令牌。([#590](https://github.com/TyControls/TyControls/issues/590)、[#593](https://github.com/TyControls/TyControls/issues/593))
- macOS：主窗体没有菜单栏的程序没有应用程序菜单，Cmd+Q 不起作用。([#589](https://github.com/TyControls/TyControls/issues/589))
- GTK：没设字体的文字，字体名读出来是 default，存成 RTF 也是这个名字。([#634](https://github.com/TyControls/TyControls/issues/634))
- GTK：窗口里有富文本编辑器和粘贴动作时，程序闲着也占 CPU。([#642](https://github.com/TyControls/TyControls/issues/642))
- GTK：图标字体的临时文件在程序退出后没有删掉。([#638](https://github.com/TyControls/TyControls/issues/638))
- GTK3：图标字体的图标画成缺字方框；图片上有很多小洞；半透明的控件透出桌面；鼠标经过页签、列表时背景闪烁；`TTyListView` 自绘时默认画的行没有底色。([#594](https://github.com/TyControls/TyControls/issues/594)、[#595](https://github.com/TyControls/TyControls/issues/595)、[#602](https://github.com/TyControls/TyControls/issues/602)、[#636](https://github.com/TyControls/TyControls/issues/636)、[#646](https://github.com/TyControls/TyControls/issues/646))
- GTK3 的 Wayland 会话：模态对话框拖不动；菜单点别处关不掉、弹到别的显示器上、圆角外有方角；选了子菜单里的项目之后菜单栏挡住点击；输入法的候选窗口偏离光标。([#596](https://github.com/TyControls/TyControls/issues/596)、[#597](https://github.com/TyControls/TyControls/issues/597)、[#598](https://github.com/TyControls/TyControls/issues/598)、[#599](https://github.com/TyControls/TyControls/issues/599)、[#600](https://github.com/TyControls/TyControls/issues/600)、[#601](https://github.com/TyControls/TyControls/issues/601))

## [4.0.0-alpha1] — 2026-12-17

4.0 的第一个预览版。alpha 的意思是功能还没定型，接口也可能再改；这一版用来试用和报告问题。这里只列出和 3.x 不一样的地方以及主要的新功能，完整的更新内容随 4.0.0 一起给出。3.0 继续发 3.0.x 修复版。

### 试用之前

- 先备份工程。用 4.0 保存过的窗体会写进新的属性，3.x 就打不开了。
- IDE 的包列表里版本显示为 3.99.1，About 对话框和每个组件的 `Version` 属性显示 4.0.0-alpha1。到 RC1 之前包的版本都是 3.99.x，RC1 就是 4.0.0。代码里要判断版本，比较 `TyFullVersion`，这一版是 3990100，写法见[判断库的版本](docs/subclassing.md#8-判断库的版本)。
- 运行时包多依赖一个 Lazarus 自带的包 `Printer4Lazarus`。数据感知控件在新包 `tycontrols_db` 里，安装设计期包 `tycontrols_dt` 时会一起装上。
- 示例分到两个目录：各个控件的示例在 `examples/classic`，整个应用的演示在 `examples/modern`。([#312](https://github.com/TyControls/TyControls/issues/312))
- 想先看看效果，[发布页](https://github.com/TyControls/TyControls/releases)上有编好的示例程序和主题编辑器，Windows、Linux、macOS 都有，解开就能运行，不用装 Lazarus。([#584](https://github.com/TyControls/TyControls/issues/584))
- Online Package Manager 里仍是 3.0.x。

### 变更

打开 3.x 的工程时要留意这些改动。标 **不兼容** 的会让代码编译不过或窗体载入出错；其余的能照常编译，但表现和 3.x 不同。

- **不兼容** 控件分成了两层：`TTyCustomXxx` 放实现，`TTyXxx` 只发布属性。从别的控件派生的控件改挂在 Custom 类下面，不再是原来那个控件的后代：`TTyMaskEdit`、`TTyNumericEdit` 不再是 `TTyEdit`，`TTyToolButton`、`TTyGlyphButton` 不再是 `TTyButton`，`TTyCheckListBox` 不再是 `TTyListBox`，`TTyStringGrid` 不再是 `TTyDrawGrid`。对它们用 `is` 得到 False，用 `as` 抛 `EInvalidCast`；要表示“任意编辑框”，就判 `TTyCustomEdit`。完整的对照表见[从 TyControls 控件派生](docs/subclassing.md#7-从-30-升级)。([#8](https://github.com/TyControls/TyControls/issues/8))
- **不兼容** 事件参数和属性的类型改成了 Custom 类：`TTyTreeView` 的事件、`TTyHeaderControl` 的事件、`TTyStatusBar.OnDrawPanel` 等的 `Sender` 是 `TTyCustomXxx`；所有的 `Controller` 是 `TTyCustomStyleController`，`IconFont` 是 `TTyCustomIconFont`，`TTyForm.TitleBar` 是 `TTyCustomTitleBar`，`TTyPageControl.ActivePage` 是 `TTyCustomTabSheet`。处理过程的声明和接收这些值的变量要改类型，窗体文件不用改。([#8](https://github.com/TyControls/TyControls/issues/8))
- **不兼容** `TTyCustomControl`、`TTyGraphicControl`、`TTyComponent` 不再发布任何属性。直接从它们派生的自定义控件少了 `Enabled`、`Visible`、`Font`、`OnClick` 等约 50 个属性，旧窗体载入时报 Unknown property，要在自己的类里重新发布。通过这些类或任何 Custom 类的引用访问 `OnMouseDown`、`DragMode` 这类成员也编译不过。([#8](https://github.com/TyControls/TyControls/issues/8))
- **不兼容** 字形按钮一族（`TTyGlyphButton`、`TTySpeedButton`、`TTyToolButton` 等）和 `TTyToolBar` 的 `Images`、`HotImages`、`DisabledImages`，以及 `TTyRibbonBackstage.Images`，改成接图像列表（`TCustomImageList`），不再接 `TTyImageCollection`。旧窗体里指向图片集的引用载入时被丢掉，设计器里会提示；放一个 `TTyVirtualImageList`，`Collection` 设成原来的图片集，`AutoFill` 设为 True，再让按钮指向它。代码里把图片集赋给 `Images` 编译不过。([#308](https://github.com/TyControls/TyControls/issues/308))
- **不兼容** 表格的 `Header` 是 `TTyGridHeader`，不再是 `TTyHeader` 的后代。把它赋给 `TTyHeader` 类型变量的代码要改类型。([#130](https://github.com/TyControls/TyControls/issues/130))
- **不兼容** 表格去掉了可以覆写的 `TreeLineFromAbove`，覆写过它的派生类要删掉这个方法。([#350](https://github.com/TyControls/TyControls/issues/350))
- **不兼容** `TTySpinEdit` 改从 `TTyCustomEdit` 派生。派生类里用到的 `FEditText`、`FCaret`、`SyncBufferToValue`、`CaretPixelX` 等没有了，改用 `Text`、`CaretPos`、`SyncTextToValue`、`CaretPixelXAt`，完整的名单见 [spinedit.md](docs/controls/spinedit.md)。([#190](https://github.com/TyControls/TyControls/issues/190))
- **不兼容** `TTyHeaderControl.Sections` 改成集合，`Sections[i]` 拿到的是那一节本身。自己拼一条 `TTyHeaderSection` 记录再赋给 `Sections[i]` 的代码，要改成直接改那一节的属性或用 `Sections.Add`；`TTyHeaderSectionArray` 去掉了。([#427](https://github.com/TyControls/TyControls/issues/427)、[#428](https://github.com/TyControls/TyControls/issues/428))
- **不兼容** `TTyIconFont.Version`（字形变更计数）改名为 `ChangeStamp`；`Version` 现在和其他组件一样是库的版本字符串。([#8](https://github.com/TyControls/TyControls/issues/8))
- **不兼容** `TyFontStylesOf`、`TyFontWeightWithStyle` 从 `tyControls.Types` 挪到了 `tyControls.Painter`，直接调用它们的单元要在 uses 里加上 `tyControls.Painter`。([#227](https://github.com/TyControls/TyControls/issues/227))
- **不兼容** `TTyState` 多了一个成员 `tysInactive`，排在最后。以 `TTyState` 为下标的常量数组要多写一项；对它写的 `case` 没有 `else` 时会多一条警告。([#567](https://github.com/TyControls/TyControls/issues/567))
- **不兼容** Windows：`TyNcFullFrameEat`、`TyWin32SetEdgePassthrough`、`TyNcSetEdgePassthrough` 删掉了，`TyNcApplyResize` 的参数变了。([#313](https://github.com/TyControls/TyControls/issues/313))
- 窗体不再需要 `Surface`。`TTyFormSurface` 已经废弃，5.0 删除：工程里还用着它时有一条编译警告，窗体照常载入和运行。新建窗体的模板和所有示例都不带它；要从旧窗体里去掉，在设计器里右键窗体选“Move controls out of the Surface”，或者运行 `scripts/remove-form-surface.py`。([#300](https://github.com/TyControls/TyControls/issues/300)、[#301](https://github.com/TyControls/TyControls/issues/301)、[#302](https://github.com/TyControls/TyControls/issues/302))
- Windows：顶层 `TTyForm` 的 `Width`、`Height` 就是看得见的窗口，写多少是多少，读回来是同一个数，存下来再设回去不再缩一圈。有阴影、能改大小的窗体比 3.x 大 14×7 像素（设计成 420×300 的窗口，3.x 显示成 406×293）。为尺寸漂移自己写过补偿的代码要删掉，不然窗口每次启动都变大。([#313](https://github.com/TyControls/TyControls/issues/313))
- Windows 10 及更早的版本上，`TTyForm` 四周不再有系统边框：Windows 7 没有毛玻璃框，Windows 8、10 没有那条 1 像素的线。改大小靠窗口自己最外面的 6 像素，贴边的控件在这一条里按下是改大小；嵌入的其他进程的窗口（比如浏览器控件）盖住的那段边拖不动。要用系统边框，在主题里写 `window-frame: system`。([#313](https://github.com/TyControls/TyControls/issues/313))
- 每个 `TTyForm` 都触发 `OnPaint`（3.x 从不触发），在窗体整个画完之后。([#314](https://github.com/TyControls/TyControls/issues/314)、[#316](https://github.com/TyControls/TyControls/issues/316))
- 没设 `Controller` 的顶层窗体画默认主题的背景，不再画 LCL 的 `Color`。要固定一种颜色，写 `StyleOverride := 'background: #RRGGBB;'`。([#563](https://github.com/TyControls/TyControls/issues/563))
- 窗体的 `Color` 由新属性 `ThemedColor`（默认 True）决定是否跟主题。3.x 设计器写进 `.lfm` 的主题底色读进来照样跟主题变，下次保存时这一行就没了；要保留自己选的颜色，在对象检查器里再设一次 `Color`，会一起存下 `ThemedColor = False`。([#564](https://github.com/TyControls/TyControls/issues/564))
- 窗体换主题时自己更新标题栏高度、颜色和窗口效果，不用再调用 `ApplyChromeTheme`。以前靠不调用它来留住旧窗框的程序，现在也会跟着变。([#568](https://github.com/TyControls/TyControls/issues/568))
- 主标题栏的高度不再写进 `.lfm`（设了 `TitleHeight` 的除外），设计器里显示的就是运行时的高度，在设计器里拖栏高会弹回去。`TitleHeight := 0` 表示跟主题，3.x 里是 0 高。([#565](https://github.com/TyControls/TyControls/issues/565))
- Windows：`WindowState := wsFullScreen` 是真正的全屏，盖住任务栏，直角，不能拖边，3.x 只是最大化。正好占满整块屏幕的普通窗口也变成直角。([#575](https://github.com/TyControls/TyControls/issues/575))
- 背景是图片的窗体上，透明、半透明或没写背景的标题栏露出背景图，不用再写 `background-under-titlebar: true`，以前那里是一条黑带。([#576](https://github.com/TyControls/TyControls/issues/576))
- 按钮的高度下限降到“一行内容加边框”（内置主题 17 到 19 像素），原来的下限现在叫 `ComfortableHeight`。存的高度比它小的按钮按存的高度显示：IDE 存的窗体多半带着旧的 `Constraints.MinHeight`，看不出变化，手写的窗体文件会变。切到现代密度时存了高度的按钮不再被撑高，要跟着变大就把高度设成 `ComfortableHeight`，或者不存高度。拿 `Constraints.MinHeight` 当行高的代码改用 `ComfortableHeight`。([#241](https://github.com/TyControls/TyControls/issues/241))
- 分体工具按钮的箭头区改成贴着外缘的一条，默认 14 像素（`--toolbar-drop-arrow-width`，原来是 18 像素，算在内边距里面）。按钮主体变大，能点的范围跟着变；`DropDownWidth` 从按钮外缘量起；从右到左时箭头在左边。([#299](https://github.com/TyControls/TyControls/issues/299))
- 关联了动作的工具按钮跟着动作的 `Checked` 按下和弹起，代码里设的 `Down` 会被盖掉；3.x 不看动作的 `Checked`。([#449](https://github.com/TyControls/TyControls/issues/449))
- `TTyControlBar` 的 `BandGrippers` 默认 True：每个子控件前面有自己的抓手，同一行后面的子控件各往右挪一个抓手的宽度。要原来每行一个抓手的样子，设为 False。([#477](https://github.com/TyControls/TyControls/issues/477))
- 竖排的 `TTyCoolBar` 不再改动带里控件的 `Align`；`alTop` 的工具条没设带宽时，长度跟着按钮的行数走。([#549](https://github.com/TyControls/TyControls/issues/549))
- 能关闭的页签上，鼠标中键点页签就关掉它（`MiddleClickClose`，默认 True），`OnTabClose` 照样能拦，固定的页签不关。自己处理中键的程序把它设为 False。([#215](https://github.com/TyControls/TyControls/issues/215))
- 表格分组：默认在展开的组末尾加一行小计（`GroupFooters` 默认 `gfWhenExpanded`），组名占满分组行，折叠的组把小计写在分组行上；分组行和组尾行有淡底色，标题半粗。要 3.x 的样子，设 `GroupFooters := gfNone`。([#349](https://github.com/TyControls/TyControls/issues/349))
- 表格分组：单击分组行是把光标放上去，双击或点展开符号才折叠、展开（`GroupToggle := gtRowClick` 改回单击切换）。方向键、翻页、Ctrl+Home、Ctrl+End 会停在分组行上；在分组行上按回车是折叠、展开，不触发 `OnReturn`。([#346](https://github.com/TyControls/TyControls/issues/346))
- 表格分组：每一级的组按那一列的 `GroupDirection` 排，点列头排序只排组里的行，不再改变组的先后。([#343](https://github.com/TyControls/TyControls/issues/343))
- 分过组的表格保存的布局串开头是 `TYGRIDLAYOUT/2`，3.x 读不了；没分过组的表格仍写 3.x 能读的 `TYGRIDLAYOUT/1`。([#351](https://github.com/TyControls/TyControls/issues/351))
- 表格的树形列默认和 `TTyTreeView` 一个样子，连线和展开符号跟着皮肤走，根和根之间也连线。要原来只有缩进和三角的样子，设 `TreeLines := tlNone`。([#350](https://github.com/TyControls/TyControls/issues/350))
- 表格同时开着分组和树形列时分组优先，树形列当普通列显示，折叠的节点不再藏起它下面的行；取消分组后树照原样回来。([#359](https://github.com/TyControls/TyControls/issues/359))
- 表格的树形列只在一行下面没有行时才问 `OnGetHasChildren`。([#352](https://github.com/TyControls/TyControls/issues/352))
- `TTySpinEdit` 有了选区、剪贴板、撤销和右键菜单。点进去时光标落在点的地方，不再全选；用键盘进入时照旧全选（`AutoSelect`）。([#190](https://github.com/TyControls/TyControls/issues/190))
- `TTyComboEdit` 现在属于编辑按钮一族：下拉箭头有悬停和按下的底色，只读时画成禁用，整个高度都能点中；点箭头不再触发编辑框的 `OnClick`、`OnDblClick`。([#334](https://github.com/TyControls/TyControls/issues/334))
- 设了 `Reversed` 的 `TTyTrackBar`，方向键、滚轮、PageUp、PageDown、Home、End 跟着屏幕走，值变化的方向和 3.x 相反。([#182](https://github.com/TyControls/TyControls/issues/182))
- `TTyCheckListBox` 里用 `ItemEnabled` 关掉的行文字变暗（主题新规则 `TyListItem:disabled`）。([#211](https://github.com/TyControls/TyControls/issues/211))
- `TTyLinkLabel` 改成窗口化控件，链接能用键盘走到和打开。在同一个父控件里它总在图形控件上面，多占一个窗口句柄；它自己画父控件的主题背景，父控件在 `OnPaint` 里画的东西不再从链接下面透出来；IDE 里再保存时每个链接标签多一行 `TabOrder`。([#426](https://github.com/TyControls/TyControls/issues/426))
- 滚动条从不拿焦点。3.x 里 `TTyScrollBar` 设 `TabStop := True` 还能要回焦点，4.0 里这个属性只为旧窗体能载入，不起作用。要用键盘操作单独摆放的滚动条，在宿主里把按键转给 `ScrollByKey`。([#55](https://github.com/TyControls/TyControls/issues/55)、[#56](https://github.com/TyControls/TyControls/issues/56))
- `TTyRelativePanel` 的规则：同时贴左右两边的控件被拉宽，指向没设规则的兄弟时按兄弟的实际位置摆，只有一个方向有规则时另一个方向保持原位，每次自动重新布局都套用规则；子控件的 `BorderSpacing` 也生效了。用到这些的布局位置会变，对照表见 [relativepanel.md](docs/controls/relativepanel.md)。([#473](https://github.com/TyControls/TyControls/issues/473)、[#550](https://github.com/TyControls/TyControls/issues/550))
- 3.0 只在对象检查器里藏起来的那些不起作用的属性（数值框的 `CharCase`，只能选的组合框的 `MaxLength`、`CharCase`、`ReadOnly`，文本输入的 `ChildSizing` 等），4.0 不再发布。旧窗体照常打开，再保存时这几行就没了。([#130](https://github.com/TyControls/TyControls/issues/130)、[#192](https://github.com/TyControls/TyControls/issues/192))
- 打开、保存对话框的左栏默认是“位置”面板，不再是目录树；要 3.x 的树，把 `LeftPane` 设成 `fdpFolderTree`。对话框默认高了 40 像素。用 `TyBuildFileDialog` 自己建窗体的代码要注意：不是目录树模式时 `ShellTree` 是 nil。([#246](https://github.com/TyControls/TyControls/issues/246))
- Linux 和 macOS 上，`TTySelectPathDialog` 返回的 `Directory` 把符号链接换成实际路径，和 LCL 的 `TSelectDirectoryDialog` 一样。要保留链接本身，在 `Options` 里加上 `ofNoResolveLinks`。([#28](https://github.com/TyControls/TyControls/issues/28))
- 没设 `Controller` 的控件跟随父控件链上最近的那个 `Controller`，3.x 一律用全局主题。容器上设过局部主题的旧窗体，里面控件的外观可能会变；要保持原样，在代码里把子控件的 `Controller` 设成 `TyDefaultController`。没设 `Controller` 的弹出菜单跟随弹出它的控件，没有的话跟随它的 `Owner`。([#487](https://github.com/TyControls/TyControls/issues/487)、[#543](https://github.com/TyControls/TyControls/issues/543))
- 内置主题的 `ghost` 按钮（工具条按钮、计算器按键、文件对话框的后退和前进按钮等）静止和禁用时不画底色、边框和阴影。classic 里它静止时是平的，悬停时凸起，按下时凹下；bootstrap 里它是无底无边的蓝字，原来的描边按钮改用新变体 `outline`（`StyleClass := 'outline'`）。([#578](https://github.com/TyControls/TyControls/issues/578)、[#581](https://github.com/TyControls/TyControls/issues/581))
- 标题栏里的菜单栏，顶层菜单项带上 `on-titlebar` 变体：office、classic、xp、showcase 里变成浅色字，悬停和展开时是一层罩色。菜单栏自己的 `StyleClass` 也作用到顶层项上。([#577](https://github.com/TyControls/TyControls/issues/577))
- win10、win11、macos、adwaita、breeze、ubuntu、fluent 里，窗口不在前台时标题文字变暗（新令牌 `--caption-ink-inactive`），标题栏里的菜单文字也跟着变暗。([#567](https://github.com/TyControls/TyControls/issues/567))
- `TTyDialog` 在 `TyForm` 之后还会取 `TyForm.dialog` 的样式；主题里本来写了 `.dialog` 变体规则的，会用到对话框上。([#566](https://github.com/TyControls/TyControls/issues/566))
- 日历和下拉日历里，鼠标移过日期时有悬停底色。主题里一直写着 `TyCalendarCell:hover`，3.x 没画出来；不要的话把它的 `background` 设成 `none`。([#457](https://github.com/TyControls/TyControls/issues/457)、[#458](https://github.com/TyControls/TyControls/issues/458)、[#459](https://github.com/TyControls/TyControls/issues/459))
- 渐变按 sRGB 直接插值，两色渐变的中段比 3.x 略暗。
- 按钮不再把图片集里的图整片染成文字色，图片保持自己的颜色；单色的蒙版图标要跟着主题变色，在图像列表上打开 `TintImages`。写了 `ImageName` 就按名字找图，列表里没有这个名字就不画。关联了动作、自己又不画图标的按钮会用动作的 `ImageIndex`，只有标题的按钮打开后可能多出一个图标。([#308](https://github.com/TyControls/TyControls/issues/308))
- `TTyGlyphImageList` 已废弃，5.0 删除，改用 `TTyVirtualImageList`（`IconFont` 加 `Names`）；用着它的单元有一条编译警告。([#310](https://github.com/TyControls/TyControls/issues/310))
- 用了 TyControls 的程序里，`TPicture` 把 `.gif` 读成 `TTyAnimatedGif`（保留所有帧），不再是 LCL 的 `TGIFImage`，所以普通 LCL `TImage` 里的 GIF 也会动；装了 TyControls 的 IDE 里也一样。老窗体里存成 `TGIFImage` 的图照常读进来，是静止的第一帧。([#454](https://github.com/TyControls/TyControls/issues/454))
- `TTyVirtualImageList` 重新填充时，等格子填好才发一次变更通知；3.x 在清空时、列表还空着就通知了。([#309](https://github.com/TyControls/TyControls/issues/309))
- GTK2：窗体沿四边留一圈 6 像素的拖边区，在客户区外面，所以窗口比 `Width`×`Height` 各大 12 像素；所有控件都在客户区里，布局和 Windows、macOS 一样。([#304](https://github.com/TyControls/TyControls/issues/304))
- Qt5、Qt6 和 GTK3：客户区铺满整个窗口，窗口最外 6 像素盖在控件上面，用来拖边改大小，那里点不到下面的控件；3.x 带 `Surface` 的窗体在 Qt 上四周那一圈没有了。([#304](https://github.com/TyControls/TyControls/issues/304))

### 新增

- `TTyRichEdit`：自绘的富文本编辑器，可以编辑文字和段落格式、列表、表格、图片，读写 RTF 和纯文本，没改过的 RTF 存回去逐字节一样；可以注册自己的文件格式。配套有标尺 `TTyRichEditRuler` 和一组动作，示例是 `examples/classic/richedit` 里的 TyWordpad。([#222](https://github.com/TyControls/TyControls/issues/222)、[#251](https://github.com/TyControls/TyControls/issues/251))
- 打印：`TTyPrintDialog`、`TTyPrinterSetupDialog`、`TTyPageSetupDialog`；`TTyRichEditPrinter` 打印富文本，有打印预览、画页眉页脚和页码的事件、进度和取消。([#444](https://github.com/TyControls/TyControls/issues/444)、[#518](https://github.com/TyControls/TyControls/issues/518)、[#519](https://github.com/TyControls/TyControls/issues/519)、[#520](https://github.com/TyControls/TyControls/issues/520))
- 数据感知控件，在单独的 `tycontrols_db` 包里：编辑框、数字框、日期、组合框、列表框、查找控件、复选框、开关、分段、评分、图片、备注、富文本，以及 `TTyDBGrid`、`TTyDBNavigator`、`TTyDBCtrlGrid`。([#34](https://github.com/TyControls/TyControls/issues/34)、[#468](https://github.com/TyControls/TyControls/issues/468)、[#469](https://github.com/TyControls/TyControls/issues/469))
- `TTyTerminalView`：终端控件，负责解析、缓冲和绘制，伪终端由宿主提供。([#4](https://github.com/TyControls/TyControls/issues/4))
- 工具窗口工作台：`TTyToolWindowBar` 做 IDE 式的侧栏和底栏，`TTyToolWindowManager` 管工具窗口在各栏间拖动和保存布局。([#5](https://github.com/TyControls/TyControls/issues/5)、[#217](https://github.com/TyControls/TyControls/issues/217))
- `TTyPropertyGrid`：列出一个对象的 published 属性，按类型配编辑器，改了直接写回；`TTyValueListEditor` 也能当不在本进程里的对象的属性表用。([#65](https://github.com/TyControls/TyControls/issues/65)、[#219](https://github.com/TyControls/TyControls/issues/219))
- `TTyFrame`：可嵌入视图的设计期基类，透出宿主的主题背景。([#208](https://github.com/TyControls/TyControls/issues/208))
- 布局容器：`TTyFlowPanel`、`TTyStackPanel`、`TTySplitView`、`TTyNavigationView`、`TTyPageScroller`、`TTyAccordion`。([#218](https://github.com/TyControls/TyControls/issues/218)、[#470](https://github.com/TyControls/TyControls/issues/470)、[#471](https://github.com/TyControls/TyControls/issues/471)、[#474](https://github.com/TyControls/TyControls/issues/474)、[#475](https://github.com/TyControls/TyControls/issues/475)、[#479](https://github.com/TyControls/TyControls/issues/479))
- 编辑框：`TTyEditButton`（两边都能放按钮）、`TTyFileNameEdit`、`TTyDirectoryEdit`、`TTyLabeledEdit`、`TTySearchBox`、`TTyHotKey`。([#334](https://github.com/TyControls/TyControls/issues/334)、[#335](https://github.com/TyControls/TyControls/issues/335)、[#336](https://github.com/TyControls/TyControls/issues/336)、[#434](https://github.com/TyControls/TyControls/issues/434)、[#435](https://github.com/TyControls/TyControls/issues/435)、[#436](https://github.com/TyControls/TyControls/issues/436))
- `TTyControlList`：用一个条目模板画出的虚拟列表，可以多列、多选。([#483](https://github.com/TyControls/TyControls/issues/483))
- 滑块：`TTyMultiTrackBar`、`TTyRangeTrackBar`、`TTyGradientTrackBar` 做多个值、区间和渐变色标；`OnDrawThumb` 自己画滑块；`TTyTrackBar` 有了 `SelStart`、`SelEnd`、`ShowSelRange`，拖动时可以显示数值提示。([#36](https://github.com/TyControls/TyControls/issues/36)、[#37](https://github.com/TyControls/TyControls/issues/37)、[#242](https://github.com/TyControls/TyControls/issues/242)、[#425](https://github.com/TyControls/TyControls/issues/425))
- 颜色：颜色卡片 `TTyColorPalette`（自动、主题颜色及深浅、标准色、最近用过的颜色）；`TTyColorToolButton` 点按钮应用颜色，点箭头弹出卡片；工具按钮和快捷按钮图标下可以有色条；工具按钮的下拉可以是一个弹出框。([#294](https://github.com/TyControls/TyControls/issues/294)、[#295](https://github.com/TyControls/TyControls/issues/295)、[#296](https://github.com/TyControls/TyControls/issues/296)、[#297](https://github.com/TyControls/TyControls/issues/297)、[#298](https://github.com/TyControls/TyControls/issues/298))
- 对话框：`TTyTaskDialog`；`TTyOpenTextFileDialog`、`TTySaveTextFileDialog` 选编码；消息框可以指定默认按钮；文件对话框的左栏是位置面板，有浏览事件，可以改按钮和标签文字、加自己的控件，选文件夹对话框能选多个。([#440](https://github.com/TyControls/TyControls/issues/440)、[#441](https://github.com/TyControls/TyControls/issues/441)、[#442](https://github.com/TyControls/TyControls/issues/442)、[#443](https://github.com/TyControls/TyControls/issues/443)、[#246](https://github.com/TyControls/TyControls/issues/246))
- Shell 控件：`TTyShellChangeNotifier` 监视文件夹，列表和树随之刷新；Windows 和 macOS 上用系统图标，Windows 上可以弹资源管理器的右键菜单；就地改名、自定义列、卷标、按属性筛选。([#445](https://github.com/TyControls/TyControls/issues/445)、[#446](https://github.com/TyControls/TyControls/issues/446)、[#447](https://github.com/TyControls/TyControls/issues/447)、[#448](https://github.com/TyControls/TyControls/issues/448))
- 窗体：标题栏和控件直接放在 `TTyForm` 上，不用 `Surface`；`TTyForm` 能放进页签里当一页用；设计器里画出主题背景；有 `StyleClass`，对象检查器里有 `StyleOverride`、`StyleClass` 的编辑器；照 `BorderStyle` 决定能不能改大小；可以设透明色键。([#301](https://github.com/TyControls/TyControls/issues/301)、[#314](https://github.com/TyControls/TyControls/issues/314)、[#486](https://github.com/TyControls/TyControls/issues/486)、[#452](https://github.com/TyControls/TyControls/issues/452)、[#562](https://github.com/TyControls/TyControls/issues/562)、[#566](https://github.com/TyControls/TyControls/issues/566)、[#570](https://github.com/TyControls/TyControls/issues/570))
- 容器有 `ParentBackground`（默认 False）：设为 True 后不画自己的底，后面的颜色、渐变或背景图透出来。([#582](https://github.com/TyControls/TyControls/issues/582))
- 主题：控制器跟随父控件；派生控件的类型键沿用父类的主题规则；新状态 `:inactive`；主题引擎可以脱离 LCL 编译，给 WebAssembly 等别的宿主用。([#487](https://github.com/TyControls/TyControls/issues/487)、[#14](https://github.com/TyControls/TyControls/issues/14)、[#567](https://github.com/TyControls/TyControls/issues/567)、[#227](https://github.com/TyControls/TyControls/issues/227))
- 主题编辑器（`tools/themebuilder`）：边写 `.tycss` 边预览，标出写错的行，也可以接大模型起草和修改主题。([#7](https://github.com/TyControls/TyControls/issues/7))
- 图像：所有显示图标的控件都用 `Images` 加 `ImageIndex`、`ImageName`；`TTyVirtualImageList` 有 `AutoFill`、`TintImages`，图片集变了自己跟着变；对象检查器里能从下拉里选 `ImageName`，`ImageIndex` 带预览；按钮可以按状态换图，彩色图保持原色；禁用的图可以变灰，也可以另配一张。([#308](https://github.com/TyControls/TyControls/issues/308)、[#309](https://github.com/TyControls/TyControls/issues/309)、[#311](https://github.com/TyControls/TyControls/issues/311)、[#417](https://github.com/TyControls/TyControls/issues/417)、[#418](https://github.com/TyControls/TyControls/issues/418)、[#421](https://github.com/TyControls/TyControls/issues/421))
- `TTyImage` 能播放动图。([#454](https://github.com/TyControls/TyControls/issues/454))
- 按钮：`WordWrap`、命令链接样式（`Style`、`CommandLinkHint`）、`Kind` 预设、接动作的图标。([#419](https://github.com/TyControls/TyControls/issues/419)、[#420](https://github.com/TyControls/TyControls/issues/420))
- 工具条：`Display` 选只显示图标、只显示文字或两样都显示，主题可以给所有工具条统一设；`IconSize`；能把主菜单显示成一排工具按钮；工具按钮有 `Marked` 和 `Indeterminate` 状态。([#234](https://github.com/TyControls/TyControls/issues/234)、[#235](https://github.com/TyControls/TyControls/issues/235)、[#449](https://github.com/TyControls/TyControls/issues/449)、[#450](https://github.com/TyControls/TyControls/issues/450))
- 页签：逐个页签的状态（未保存、预览、固定、提示、颜色）、中键关闭、自绘、固定宽度和最大宽度、标题折行、新建按钮和全部页签菜单、多选、对象检查器里的 `CloseButton`；标题栏里页签条的空白处能拖动窗口；`TTyTabSet` 可以禁用单个页签。([#215](https://github.com/TyControls/TyControls/issues/215)、[#226](https://github.com/TyControls/TyControls/issues/226)、[#429](https://github.com/TyControls/TyControls/issues/429)、[#430](https://github.com/TyControls/TyControls/issues/430)、[#431](https://github.com/TyControls/TyControls/issues/431)、[#432](https://github.com/TyControls/TyControls/issues/432)、[#433](https://github.com/TyControls/TyControls/issues/433)、[#498](https://github.com/TyControls/TyControls/issues/498))
- 表格分组：表头上方的分组面板和表头菜单、`HideGroupedColumns`、按首字母和年月日分组、按小计给组排序、滚动时分组行停在顶上、导出和复制带上分组行和组尾行、布局保存分组、设计期在列上设 `GroupIndex`。([#343](https://github.com/TyControls/TyControls/issues/343)、[#344](https://github.com/TyControls/TyControls/issues/344)、[#345](https://github.com/TyControls/TyControls/issues/345)、[#351](https://github.com/TyControls/TyControls/issues/351)、[#353](https://github.com/TyControls/TyControls/issues/353)、[#354](https://github.com/TyControls/TyControls/issues/354)、[#355](https://github.com/TyControls/TyControls/issues/355)、[#356](https://github.com/TyControls/TyControls/issues/356))
- 表格树形列：按编号列和父编号列建树、节点图标、三态复选框、父行和尾行上的小计、树线和展开符号的属性。表格还可以一直显示编辑器，有 `ColCount`、`ColWidths`、列的文字颜色和字形，评分格可以直接打数字。([#347](https://github.com/TyControls/TyControls/issues/347)、[#348](https://github.com/TyControls/TyControls/issues/348)、[#357](https://github.com/TyControls/TyControls/issues/357)、[#358](https://github.com/TyControls/TyControls/issues/358)、[#462](https://github.com/TyControls/TyControls/issues/462)、[#488](https://github.com/TyControls/TyControls/issues/488)、[#61](https://github.com/TyControls/TyControls/issues/61))
- 列表和树：列表框、复选列表框、列表视图、树视图、表头控件和页签都有自绘事件；列表框有虚拟模式、多列、制表位和标题行；列表视图和树视图有状态图标和叠加图标；树视图能保存和载入，列表视图有分组图标和分组页脚。([#409](https://github.com/TyControls/TyControls/issues/409)、[#410](https://github.com/TyControls/TyControls/issues/410)、[#411](https://github.com/TyControls/TyControls/issues/411)、[#412](https://github.com/TyControls/TyControls/issues/412)、[#413](https://github.com/TyControls/TyControls/issues/413)、[#414](https://github.com/TyControls/TyControls/issues/414)、[#415](https://github.com/TyControls/TyControls/issues/415)、[#416](https://github.com/TyControls/TyControls/issues/416)、[#427](https://github.com/TyControls/TyControls/issues/427))
- 输入控件：数字框能算表达式，有大小两种步长、循环和空值；组合框可以关掉边输入边筛选，有行内自动补全和 `AutoDropDown`；日期时间选择器有时间下拉、分钟步长，能整串输入；日历能多选、选区间、标记日期、显示多个月，日期格可以自绘。([#437](https://github.com/TyControls/TyControls/issues/437)、[#438](https://github.com/TyControls/TyControls/issues/438)、[#491](https://github.com/TyControls/TyControls/issues/491)、[#460](https://github.com/TyControls/TyControls/issues/460)、[#461](https://github.com/TyControls/TyControls/issues/461)、[#457](https://github.com/TyControls/TyControls/issues/457)、[#458](https://github.com/TyControls/TyControls/issues/458)、[#459](https://github.com/TyControls/TyControls/issues/459))
- 容器：`TTyButtonGroup` 和 `TTyListGroupPanel` 能当 VCL 的 `TButtonGroup`、`TCategoryButtons` 用；`TTyCoolBar` 有溢出箭头和带图标；`TTyControlBar` 的带能拖；`TTyGridPanel` 能跨行跨列、按内容定长、自动落位；`TTyRelativePanel` 的规则写进窗体文件；`TTyScrollBox` 有 `HorzScrollBar.Visible`、`VertScrollBar.Visible`，没有子控件也能设滚动范围；折叠面板和 `TTyAccordion` 的标题能带图标。([#472](https://github.com/TyControls/TyControls/issues/472)、[#473](https://github.com/TyControls/TyControls/issues/473)、[#476](https://github.com/TyControls/TyControls/issues/476)、[#477](https://github.com/TyControls/TyControls/issues/477)、[#478](https://github.com/TyControls/TyControls/issues/478)、[#480](https://github.com/TyControls/TyControls/issues/480)、[#481](https://github.com/TyControls/TyControls/issues/481)、[#482](https://github.com/TyControls/TyControls/issues/482)、[#240](https://github.com/TyControls/TyControls/issues/240))
- 其他控件：进度条的跑马灯样式和出错、暂停状态；更多忙碌动画；`TTyShape` 的虚线和填充图案；菜单分栏和自动加速键；状态栏的面板点击事件、面板里放控件；`TTyAlert` 的操作按钮；`TTyNotification` 显示在窗体里（`HostForm`）；开关的状态文字和只读；标签的省略号；复选框和单选按钮折行；`TTyBalloonHint` 自定义图标和延时。([#492](https://github.com/TyControls/TyControls/issues/492)、[#455](https://github.com/TyControls/TyControls/issues/455)、[#453](https://github.com/TyControls/TyControls/issues/453)、[#451](https://github.com/TyControls/TyControls/issues/451)、[#212](https://github.com/TyControls/TyControls/issues/212)、[#214](https://github.com/TyControls/TyControls/issues/214)、[#216](https://github.com/TyControls/TyControls/issues/216)、[#424](https://github.com/TyControls/TyControls/issues/424)、[#423](https://github.com/TyControls/TyControls/issues/423)、[#422](https://github.com/TyControls/TyControls/issues/422)、[#456](https://github.com/TyControls/TyControls/issues/456))
- 从 Delphi VCL 迁移的说明：[vcl-migration.md](docs/vcl-migration.md)。
- 新的整页演示在 `examples/modern`：后台管理、看板、日历、聊天、能源大屏、文件、邮件、音乐、菜谱等。([#370](https://github.com/TyControls/TyControls/issues/370)、[#383](https://github.com/TyControls/TyControls/issues/383)、[#500](https://github.com/TyControls/TyControls/issues/500))

### 修复

- 工具条、状态栏和滚动框的视口，主题背景没铺满时，露出来的地方画父控件的背景，以前那里什么都不画。([#582](https://github.com/TyControls/TyControls/issues/582))
- 背景是图片的窗体上，带 `opacity` 的控件（比如禁用的按钮）朝背景图变淡，四角不再发白。([#579](https://github.com/TyControls/TyControls/issues/579))
- GTK2 上，图标字体的图标不再画成缺字方框。([#585](https://github.com/TyControls/TyControls/issues/585))

## [3.0.6] — 2026-12-24

3.0 的修复版。主题载入、重画和长文本快了很多；弹出框、菜单、工具条、功能区、滑块和剪贴板修了一批问题；GTK3 程序现在要用 Lazarus 5.0 编译。

### 新增

- 标题栏的 `--titlebar-caption` 令牌：设成 `own` 时，标题栏只显示自己的 `Caption`，空着就不显示标题。([#557](https://github.com/TyControls/TyControls/issues/557))
- StyleOverride 编辑器的参考列表只列当前控件用得上的属性和令牌。([#501](https://github.com/TyControls/TyControls/issues/501))
- `TyRepositoryUrl`、`TyIssuesUrl`：仓库和 issue 页的地址。([#552](https://github.com/TyControls/TyControls/issues/552))

### 变更

- **GTK3 程序要用 Lazarus 5.0 或更新的版本编译**，用旧版本会直接报错并说明原因。Windows、macOS、GTK2、Qt5、Qt6 仍是 Lazarus 3.0 起。([#640](https://github.com/TyControls/TyControls/issues/640)、[#641](https://github.com/TyControls/TyControls/issues/641))
- 窗体的主标题栏 `Caption` 为空时显示窗体的标题，并跟着它变。要让标题空着，在标题栏的 `StyleOverride` 里写 `--titlebar-caption: own`。([#485](https://github.com/TyControls/TyControls/issues/485)、[#557](https://github.com/TyControls/TyControls/issues/557))
- `TTyTreeView`：`ScrollBars` 不让显示滚动条的方向，用键盘、滚轮和 `ScrollIntoView` 照样能滚。原来靠 `ssNone` 固定不动的树，内容放不下时现在会滚。([#559](https://github.com/TyControls/TyControls/issues/559))
- `TTyTrackBar`：每次拖动、按键、滚轮改了值之后都触发 `OnEditingDone`，原来只在焦点离开时触发。([#604](https://github.com/TyControls/TyControls/issues/604))
- `TTyTrackBar`：`AutoSize` 跟随 `ShowValue`、`Orientation` 和主题，显示数值的滑块一开始就留出数值的位置，会比原来刚显示时厚。([#605](https://github.com/TyControls/TyControls/issues/605))
- 内置主题里，按下的按钮（`Down`）、选中的 `ghost` 按钮和 `TTyButtonGroup` 选中的那一段，看上去和没按下的不一样了。([#581](https://github.com/TyControls/TyControls/issues/581)、[#611](https://github.com/TyControls/TyControls/issues/611))
- `TTyCheckListBox`、`TTyCheckComboBox` 的勾选框不再随行高变大，大小由 `--checkbox-size` 决定。([#590](https://github.com/TyControls/TyControls/issues/590))
- `TTyImage`、`TTyImageView`：没设 `Transparent` 的 BMP 图片画全，和左下角像素同色的地方不再是透明的。([#648](https://github.com/TyControls/TyControls/issues/648))
- 两个 `TTyPopover` 共用一个 `Content` 时，后一个弹出，前一个就收起。([#665](https://github.com/TyControls/TyControls/issues/665))
- 样式表里加了引号的字体名现在有效：原来写了引号、一直显示成默认字体的，会换成写的那个字体。([#673](https://github.com/TyControls/TyControls/issues/673))
- 主题里设过 `--glyph-check`、`--glyph-radio` 的，菜单里的勾和圆点也跟着换。([#672](https://github.com/TyControls/TyControls/issues/672))
- `TyHomepageUrl` 改为官网地址。用它拼 issue 地址的代码，改用 `TyIssuesUrl`。([#552](https://github.com/TyControls/TyControls/issues/552))

### 修复

- 带主题的按钮、面板等放在 `TImage` 上时，圆角外和透明的部分露出窗体的颜色，不是下面的图片。([#394](https://github.com/TyControls/TyControls/issues/394))
- 从子菜单打开模态窗口，关掉窗口时报访问冲突。([#612](https://github.com/TyControls/TyControls/issues/612))
- 菜单行高时，勾被拉得又高又瘦。([#672](https://github.com/TyControls/TyControls/issues/672))
- Windows：别的程序正占着剪贴板时，复制、剪切、粘贴不起作用，也没有提示。现在会重试，约 1 秒后才放弃。([#632](https://github.com/TyControls/TyControls/issues/632))
- Windows：通知卡片、气泡提示和组合框的建议列表一出现，开着的弹出框就关了。([#615](https://github.com/TyControls/TyControls/issues/615)、[#628](https://github.com/TyControls/TyControls/issues/628))
- 切到别的程序再回来，控件的焦点框没有跟着去掉或显示。([#630](https://github.com/TyControls/TyControls/issues/630))
- 样式表里不能写中文字体名；字体名加了引号就找不到字体；用 `LoadThemeCss` 载入开头带 BOM 的文本时报错。([#673](https://github.com/TyControls/TyControls/issues/673))
- 表格里只差大小写的两段文字显示成一样的。([#663](https://github.com/TyControls/TyControls/issues/663))
- 树视图滚到底时，最后一行被截掉一截；`ScrollBars` 只留横向滚动条、行又放不下时，多出一条没有东西可滚的横向滚动条。([#556](https://github.com/TyControls/TyControls/issues/556)、[#559](https://github.com/TyControls/TyControls/issues/559))
- `TTyTrackBar` 的 `StyleOverride` 里写 `--track-thickness` 不起作用。([#603](https://github.com/TyControls/TyControls/issues/603))
- `TTyListView`：在 `OnEdited` 里增删项目，新名字写到了别的项目上；`TTyShellListView` 这时如果重新读过文件夹，会给磁盘上的另一个文件改名。([#606](https://github.com/TyControls/TyControls/issues/606)、[#607](https://github.com/TyControls/TyControls/issues/607))
- Linux 和 macOS：在 `TTyShellListView` 里改名成已有的名字，会覆盖那个文件。([#496](https://github.com/TyControls/TyControls/issues/496))
- 文件夹树的每个节点图标画了两遍。([#493](https://github.com/TyControls/TyControls/issues/493))
- 表头控件：拖分隔线时鼠标捕获被抢走后，列宽还跟着鼠标变。([#495](https://github.com/TyControls/TyControls/issues/495))
- 现代密度下，日历的中文星期名挤在一起。([#494](https://github.com/TyControls/TyControls/issues/494))
- 组合框的 `Style` 设过 `csSimple` 再改回来，下拉列表拿不到焦点。([#631](https://github.com/TyControls/TyControls/issues/631))
- `TTyToolBarEx` 的溢出按钮点开一次就可能消失，放不下的工具再也找不到；在溢出窗口里释放一个工具后，其余的工具执行了别的命令。([#668](https://github.com/TyControls/TyControls/issues/668)、[#670](https://github.com/TyControls/TyControls/issues/670))
- 窗体在缩放比例和主屏不同的显示器上时，弹出框、功能区的弹出页和工具条溢出窗口里的控件被多放大一次；最小化的功能区高度不对。([#666](https://github.com/TyControls/TyControls/issues/666)、[#667](https://github.com/TyControls/TyControls/issues/667)、[#669](https://github.com/TyControls/TyControls/issues/669))
- 用 TyControls Application 模板建的工程，在高分屏的 Windows 上是模糊的。已有的工程照[入门说明](docs/getting-started.md)打开 DPI 感知。([#644](https://github.com/TyControls/TyControls/issues/644))
- StyleOverride 编辑器的格式化会把 `:root` 和 `:hover` 这类选择器拆坏。([#503](https://github.com/TyControls/TyControls/issues/503))
- macOS：主窗体没有菜单栏的程序没有应用程序菜单，Cmd+Q 不起作用。([#589](https://github.com/TyControls/TyControls/issues/589))
- GTK2：图标字体的图标画成缺字方框。([#585](https://github.com/TyControls/TyControls/issues/585))
- GTK：图标字体的临时文件在程序退出后没有删掉。([#638](https://github.com/TyControls/TyControls/issues/638))
- GTK3：图标字体的图标画成缺字方框；图片上有很多小洞；半透明的控件透出桌面；鼠标经过页签、列表时背景闪烁。([#594](https://github.com/TyControls/TyControls/issues/594)、[#595](https://github.com/TyControls/TyControls/issues/595)、[#636](https://github.com/TyControls/TyControls/issues/636)、[#646](https://github.com/TyControls/TyControls/issues/646))
- GTK3 的 Wayland 会话：模态对话框拖不动；菜单点别处关不掉、弹到别的显示器上、圆角外有方角；选了子菜单里的项目之后菜单栏挡住点击；输入法的候选窗口偏离光标。([#596](https://github.com/TyControls/TyControls/issues/596)、[#597](https://github.com/TyControls/TyControls/issues/597)、[#598](https://github.com/TyControls/TyControls/issues/598)、[#599](https://github.com/TyControls/TyControls/issues/599)、[#600](https://github.com/TyControls/TyControls/issues/600)、[#601](https://github.com/TyControls/TyControls/issues/601))

### 性能

- 载入主题快了十几倍。([#623](https://github.com/TyControls/TyControls/issues/623))
- 程序启动更快：载入窗体时不再反复量标题，图标只向系统要一次。([#627](https://github.com/TyControls/TyControls/issues/627))
- Windows 上控件重画更快：圆角、边框和文字的开销都小了。([#626](https://github.com/TyControls/TyControls/issues/626))
- 拖大窗口更跟手。([#625](https://github.com/TyControls/TyControls/issues/625))
- 页签很多的页签条，重画和鼠标移动都快了；30 个页签重画一次原来要 0.4 秒左右。([#616](https://github.com/TyControls/TyControls/issues/616))
- 自动换行的 `TTyMemo` 放进长文本或编辑时不再卡顿；通过 `Lines` 往末尾加行，内容再多也不变慢。([#592](https://github.com/TyControls/TyControls/issues/592)、[#622](https://github.com/TyControls/TyControls/issues/622))
- 换主题时一个窗体只排一次版；`TTyImage` 不再每次重画都重新缩放图片。([#633](https://github.com/TyControls/TyControls/issues/633)、[#635](https://github.com/TyControls/TyControls/issues/635))

## [3.0.5] — 2026-12-08

3.0 的修复版。表格的分组和树形列补上了常用功能，也修了一批问题；工具条、滑块、对话框和 About 对话框有改进；Lazarus 5.0 下能编译。

### 新增

- 表格分组：每组末尾可以有一行小计（`GroupFooters`）；列的合计和小计可以设格式（`AggregateFormat`、`OnGetGroupFooterText`）；汇总多了去重计数、非空计数和自定义（`gagCountDistinct`、`gagCountFilled`、`gagCustom` 和 `OnAggregate`）；组标题可以带分组列的标题和小计（`GroupRowFormat`、`OnGetGroupText`），空值的组标题是“(空)”；可以按单元格文字以外的值分组（`OnGetGroupKey`）。([#274](https://github.com/TyControls/TyControls/issues/274)、[#275](https://github.com/TyControls/TyControls/issues/275)、[#276](https://github.com/TyControls/TyControls/issues/276)、[#277](https://github.com/TyControls/TyControls/issues/277)、[#278](https://github.com/TyControls/TyControls/issues/278))
- 表格的分组和树形列可以在代码里展开、折叠、展开到第几层，也有展开和折叠前后的事件（`ExpandGroup`、`ExpandNode`、`ExpandGroupsToLevel`、`OnGroupExpanding`、`OnNodeExpanding` 等）。([#279](https://github.com/TyControls/TyControls/issues/279))
- 表格的树形列可以画树线，展开符可以选箭头或加减号（`--grid-tree-lines`、`--grid-tree-expander` 等令牌）；Alt+→、Alt+←，小键盘的 +、-、*，以及双击，都可以展开或折叠节点。([#280](https://github.com/TyControls/TyControls/issues/280)、[#281](https://github.com/TyControls/TyControls/issues/281))
- 表格的 `InvalidateCell`、`InvalidateRow`、`InvalidateCol`、`InvalidateRange`：只重画指定的格子。([#255](https://github.com/TyControls/TyControls/issues/255)、[#252](https://github.com/TyControls/TyControls/issues/252))
- `TTyDrawGrid` 有了 `OnDrawCell`，可以自己画单元格。([#266](https://github.com/TyControls/TyControls/issues/266))
- `TyFullVersion`：可以在代码里比较的版本号，和 LCL 的 `lcl_fullversion` 一样。([#206](https://github.com/TyControls/TyControls/issues/206))
- `--toolbar-icon-size`：工具条上所有按钮用同一个图标大小。([#231](https://github.com/TyControls/TyControls/issues/231))
- `TTyTrackBar` 滑块的长度、粗细和圆角可以用令牌设置（`--track-thumb-length`、`--track-thumb-thickness`、`--track-thumb-radius`），可以做成圆形或方形滑块。([#237](https://github.com/TyControls/TyControls/issues/237))
- `--scrollbox-bars`：`TTyScrollBox` 可以不显示某个方向的滚动条。([#239](https://github.com/TyControls/TyControls/issues/239))
- 页签的关闭按钮可以只在当前页签上显示（`--tab-close-show`），颜色、底色、圆角和大小都可以用令牌设置。([#223](https://github.com/TyControls/TyControls/issues/223))
- 文件对话框的文件夹树和文件夹下拉框里有常用文件夹（桌面、文档、下载等）。([#245](https://github.com/TyControls/TyControls/issues/245))
- 列表分组面板：分组和项目可以隐藏、禁用（`Visible`、`Enabled`）；项目可以是一条分隔线（`Kind = lgikSeparator`，颜色和粗细由 `TyListGroupSeparator` 设置）；面板有 `BeginUpdate`、`EndUpdate`。([#386](https://github.com/TyControls/TyControls/issues/386))
- `TTyTreeView`、`TTyCascader`、`TTyValueListEditor` 有了 `BeginUpdate`、`EndUpdate`。([#387](https://github.com/TyControls/TyControls/issues/387))

### 变更

- 标题栏：右键弹出窗口菜单（还原、最小化、最大化、关闭），Alt+空格也能打开；自己设了 `PopupMenu` 的用自己的。可以在左侧显示图标（`ShowIcon`、`Icon`，默认不显示）。([#9](https://github.com/TyControls/TyControls/issues/9))
- `TTyForm` 上不是窗体 `TitleBar` 的那个标题栏变成副标题栏：能拖动窗口、双击最大化，没有窗口按钮。原来只作装饰的第二个标题栏会失去按钮；要保持原样，把它的 `AutoSecondary` 设为 False。([#388](https://github.com/TyControls/TyControls/issues/388))
- 页控件获得焦点时，焦点框画在当前页签上，不再整个页面描框；没有页签能显示焦点时才给页面外框描边。页面边框不再和页签带重叠，靠页签那边的角改成直角。([#389](https://github.com/TyControls/TyControls/issues/389)、[#324](https://github.com/TyControls/TyControls/issues/324))
- About 对话框改成一页居中的样式：图标、名称、开发者、版本、说明，网址和发行说明、致谢、许可证分组列出，长文本在同一窗口里另起一页，有返回。新增 `AppIcon`、`Build`、`Developer`、`SupportURL`、`IssueURL`、`ReleaseNotes`、`Credits`、`LicenseText`，留空的不显示。设计器里从 `Version` 打开的 About 也换成了这个样式。([#332](https://github.com/TyControls/TyControls/issues/332)、[#333](https://github.com/TyControls/TyControls/issues/333)、[#337](https://github.com/TyControls/TyControls/issues/337)、[#377](https://github.com/TyControls/TyControls/issues/377)、[#378](https://github.com/TyControls/TyControls/issues/378)、[#379](https://github.com/TyControls/TyControls/issues/379))
- 工具条：只显示图标、`AutoSize` 的工具按钮不再按隐藏的标题算宽度，会变窄。`ButtonHeight` 现在也决定按钮和分隔符的高度：设过比按钮高的 `ButtonHeight` 的工具条，按钮会撑满整行，没有设大小的图标会跟着变大；要按钮变高而图标不变，请设 `--toolbar-icon-size`。([#228](https://github.com/TyControls/TyControls/issues/228)、[#230](https://github.com/TyControls/TyControls/issues/230))
- 不画标题的图标按钮（比如 `ShowCaptions = False` 的工具条），`Hint` 为空时用标题作提示。([#232](https://github.com/TyControls/TyControls/issues/232))
- 对话框打开时焦点在第一个输入框上，Tab 先走完内容再到按钮。([#243](https://github.com/TyControls/TyControls/issues/243))
- 打开对话框的后退、前进、向上按钮改成和对话框里其他标记一样粗细的细箭头。([#264](https://github.com/TyControls/TyControls/issues/264))
- 文件夹树、文件夹下拉框和文件夹选择器里的驱动器显示成 `C:`，和文档一致。([#250](https://github.com/TyControls/TyControls/issues/250))
- 图像列表的 `GlyphColor` 默认值改成 `TyGlyphColorDefault`：留着原来黑色默认值的图像列表，图标字形用所在行的文字色画，深色主题下不再是黑的。([#210](https://github.com/TyControls/TyControls/issues/210))
- 表格：底部固定行改成拖它的上边改高度，往上拖变高；右侧冻结列改成拖朝里的那条边，往外拖变宽。([#373](https://github.com/TyControls/TyControls/issues/373)、[#374](https://github.com/TyControls/TyControls/issues/374))
- Windows 上关掉阴影（`window-shadow: false`）的 `TTyForm`，最大化再还原后 `Width`、`Height` 读到的是窗口减去边框，和拖动改大小之后一样。([#375](https://github.com/TyControls/TyControls/issues/375))

### 修复

- Lazarus 5.0：macOS 上包编译不过；控件一创建就不再跟随父控件的字体。([#205](https://github.com/TyControls/TyControls/issues/205)、[#207](https://github.com/TyControls/TyControls/issues/207))
- 表格拖滚动条或拖列宽时报 Out of Memory。([#252](https://github.com/TyControls/TyControls/issues/252))
- 表格的树形列：插入、删除、移动行后，折叠状态留在原来的行号上；排序把子节点和父节点分开；筛选把父节点藏掉、只剩子节点；部分滚出的单元格里展开符和树线画错位置。([#268](https://github.com/TyControls/TyControls/issues/268)、[#269](https://github.com/TyControls/TyControls/issues/269)、[#270](https://github.com/TyControls/TyControls/issues/270)、[#287](https://github.com/TyControls/TyControls/issues/287))
- 表格分组：组标题被第一列小计截断；键只差大小写或在空键下的组会混在一起，取消分组后旧的组还在；光标移到折叠的组或节点里的行时，这一行仍是隐藏的；页脚合计漏掉折叠起来的行，计数还算上了组标题行。([#273](https://github.com/TyControls/TyControls/issues/273)、[#289](https://github.com/TyControls/TyControls/issues/289)、[#285](https://github.com/TyControls/TyControls/issues/285)、[#288](https://github.com/TyControls/TyControls/issues/288))
- 表格分组：粘贴跨过组标题行或小计行时丢行；屏幕上最后一行是组行时，导出的 JSON 末尾多一个逗号；固定行里的组标题行和小计行画不出来。([#364](https://github.com/TyControls/TyControls/issues/364)、[#365](https://github.com/TyControls/TyControls/issues/365)、[#366](https://github.com/TyControls/TyControls/issues/366))
- 表格里写成 ISO 8601 的日期列，在短日期格式不用“-”时不按日期排序。([#367](https://github.com/TyControls/TyControls/issues/367))
- `OnDrawCell` 交给宿主的是单元格的可见部分，单元格部分滚出时画的内容被挤扁。([#267](https://github.com/TyControls/TyControls/issues/267))
- 窗体里写的列标题不翻译。([#290](https://github.com/TyControls/TyControls/issues/290))
- 在列表视图和树里按下已选中的行会把多选收成一项，拖动多选只带走一项。([#253](https://github.com/TyControls/TyControls/issues/253))
- 一个控件里正在拖动（选文字、拖滑块、拖列宽）时，Action 更新禁用了另一个带主题的控件，拖动就被中断。([#265](https://github.com/TyControls/TyControls/issues/265))
- 值列表编辑器、属性表：没有值的颜色行显示一个黑色色块。([#220](https://github.com/TyControls/TyControls/issues/220))
- 把另一个状态栏的 `Panels` 赋给 `TTyStatusBar` 时抛异常。([#221](https://github.com/TyControls/TyControls/issues/221))
- 工具条：`List` 关掉时，除非每个按钮都设了 `GlyphSize`，否则标题画不出来；图标叠在标题上方时，没有标题的工具图标比旁边的大得多；`TTyToolBarEx` 溢出箭头前的最后几个工具会被箭头盖住。([#229](https://github.com/TyControls/TyControls/issues/229)、[#238](https://github.com/TyControls/TyControls/issues/238)、[#233](https://github.com/TyControls/TyControls/issues/233))
- `TTyTrackBar` 的槽、滑块、刻度和数值画在焦点框上，`padding` 不起作用。([#236](https://github.com/TyControls/TyControls/issues/236))
- 可编辑的组合框：编辑框和下拉箭头之间又露出一截项目文字的结尾。([#244](https://github.com/TyControls/TyControls/issues/244))
- 可编辑的组合框（字体、字号、图像、颜色组合框等）和 `TTyComboEdit` 在下拉箭头前多留了一份内距，窄的字段一个字也显示不出来。([#369](https://github.com/TyControls/TyControls/issues/369))
- 滚动过的编辑框在左内距和边框上画出一条文字。([#338](https://github.com/TyControls/TyControls/issues/338))
- 现代密度下，对话框的标签、视图框和数字框比里面的内容窄，内容被截掉。([#248](https://github.com/TyControls/TyControls/issues/248))
- 文件列表的列标题和文件类型名没有翻译；文件对话框和过滤组合框的过滤说明没有翻译。([#249](https://github.com/TyControls/TyControls/issues/249)、[#340](https://github.com/TyControls/TyControls/issues/340))
- 文件夹下拉框在驱动器根目录下把驱动器列了两次。([#247](https://github.com/TyControls/TyControls/issues/247))
- 文件夹选择器的展开箭头不算隐藏文件夹：只含隐藏文件夹的文件夹没有箭头。([#341](https://github.com/TyControls/TyControls/issues/341))
- 自动换行可能让中日韩的右标点出现在行首（多行文本框、标签、HTML 标签）；标签里比一行还宽的单词被截掉，不折行。([#339](https://github.com/TyControls/TyControls/issues/339)、[#376](https://github.com/TyControls/TyControls/issues/376))
- 按钮在 125% 和 175% 缩放下，按首选宽度摆放时标题被截掉。([#331](https://github.com/TyControls/TyControls/issues/331))
- classic 皮肤里树的连线和 +/- 框是透明的。([#362](https://github.com/TyControls/TyControls/issues/362))
- 带主题的容器上的普通 LCL 控件画成 `clBtnFace` 灰底；现在运行时带主题的容器的 `Color` 就是它的主题底色。([#209](https://github.com/TyControls/TyControls/issues/209))
- 点打开 `TTyPopover` 的那个控件关不掉弹出框。([#213](https://github.com/TyControls/TyControls/issues/213))
- `TTyPopover`：关闭时内容带着弹出框里的位置在原窗体上闪一下，原窗体跳动；弹出期间内容原来的父控件被释放后，关闭时崩溃。功能区折叠后弹出的页面也有这两个问题。([#380](https://github.com/TyControls/TyControls/issues/380)、[#381](https://github.com/TyControls/TyControls/issues/381))
- 功能区页放不下的分组有两个或更多时，“更多”弹窗只显示最后一个。([#382](https://github.com/TyControls/TyControls/issues/382))
- 步骤条完成时的对勾和出错时的叉画满了整个圆圈。([#371](https://github.com/TyControls/TyControls/issues/371))
- 分段控件比它想要的高度矮几像素时（比如 Modern 密度下固定了 `Height`），标签的下半截被裁掉。([#384](https://github.com/TyControls/TyControls/issues/384))
- 表格、列表视图、树视图按列宽铺满时，在 125%、150% 缩放下多出滚动条，表格还可能来回重排不停（“InvalidatePreferredSize loop detected”）。([#372](https://github.com/TyControls/TyControls/issues/372))
- 表格：被底部固定行盖住的那些行，分隔线仍能拖。([#373](https://github.com/TyControls/TyControls/issues/373))
- 图像列表换了所有者后，释放用它的页签控件、页控件、功能区或树视图，之后再改这个图像列表会卡死或崩溃。([#318](https://github.com/TyControls/TyControls/issues/318))
- `TTySizeBox` 能改不能改大小的窗体（`Resizable = False`、最大化、固定边框）。([#315](https://github.com/TyControls/TyControls/issues/315))
- 标题栏挪到另一个窗体后，点关闭仍会关掉原来的窗体。([#328](https://github.com/TyControls/TyControls/issues/328))
- Windows：代码里最大化关掉阴影的 `TTyForm` 会伸到任务栏下面；设了最大尺寸的窗体最大化后，客户区比窗口还大；关掉阴影的窗体最大化再还原后大 14 px；以最大化状态显示的窗体还原后尺寸不对；最大化的窗口超出工作区的右边和下边，挡住旁边的显示器。([#326](https://github.com/TyControls/TyControls/issues/326)、[#327](https://github.com/TyControls/TyControls/issues/327)、[#375](https://github.com/TyControls/TyControls/issues/375))
- 列表分组面板自己的 `StyleOverride` 里写 `--listgroup-item-indent`、`--listgroup-item-inset` 不起作用。([#386](https://github.com/TyControls/TyControls/issues/386))
- macOS：之后对 `TTyMenuBar` 菜单的增删和更换，系统菜单栏上看不到；`TTyPopover` 圆角外和箭头两旁填着窗口底色，不透明。([#391](https://github.com/TyControls/TyControls/issues/391)、[#392](https://github.com/TyControls/TyControls/issues/392))
- 焦点在页签和页面里的控件之间直接移动时，页签条的焦点框不跟着走。([#393](https://github.com/TyControls/TyControls/issues/393))

### 性能

- 循环往图标列表里加图标，不再每加一个就重画整个列表。([#202](https://github.com/TyControls/TyControls/issues/202))
- 表格滚动和重画恢复 3.0.4 之前的速度（3.0.4 每帧慢了约 5 ms）。([#203](https://github.com/TyControls/TyControls/issues/203))
- 树和表格不再为每个展开符、勾选标记和排序标记重新查一次主题。([#204](https://github.com/TyControls/TyControls/issues/204))
- 控件自己的 `StyleOverride` 不再每读一个令牌就重新解析一次；表格每画一次要解析上百次。([#224](https://github.com/TyControls/TyControls/issues/224)、[#225](https://github.com/TyControls/TyControls/issues/225))
- 表格的树形列判断哪些行被折叠起来，不再随行数平方增长；分组小计不再每次重画都重算。([#271](https://github.com/TyControls/TyControls/issues/271)、[#272](https://github.com/TyControls/TyControls/issues/272))
- 鼠标在表格上移动时只重画悬停变化的部分，不再整个表格重画。([#390](https://github.com/TyControls/TyControls/issues/390))
- 列表视图、树视图、复选列表、扩展组合框、穿梭框和级联选择器在 `BeginUpdate` 期间的改动，到 `EndUpdate` 时一次做完。([#387](https://github.com/TyControls/TyControls/issues/387))

## [3.0.4] — 2026-11-04

3.0 的修复版。逐个核对了所有控件的属性和事件，修了不起作用的设置、崩溃和丢数据；边框和文字更清晰，表格的每个部分都能用主题设置。

### 新增

- 表格的每个部分都能用主题设置：表格线（分方向的颜色、粗细、线型、隐藏）、表头（分隔线、下方横线、内距、字重字号、已排序和已筛选的外观）、排序标记、悬停范围、选中悬停色、焦点框、冻结线和阴影、页脚横线、当前行行号。单个表格写在 `StyleOverride` 里，令牌见 [tycss 参考](docs/tycss-reference.md)。([#197](https://github.com/TyControls/TyControls/issues/197))
- 控件的 `StyleOverride` 可以写 `--` 令牌，只影响这个控件。([#98](https://github.com/TyControls/TyControls/issues/98)、[#99](https://github.com/TyControls/TyControls/issues/99))
- 列表和树的图标到文字的间距、树主列的起始留白可以用令牌设置。([#98](https://github.com/TyControls/TyControls/issues/98)、[#99](https://github.com/TyControls/TyControls/issues/99))
- 树线和展开符可以用主题设置。([#101](https://github.com/TyControls/TyControls/issues/101))
- 文本字段的左右内距和下拉箭头的留白可以用 `--pad-field`、`--field-drop-pad` 设置。([#102](https://github.com/TyControls/TyControls/issues/102)、[#103](https://github.com/TyControls/TyControls/issues/103))
- `GlyphKind` 新增 `tgNone`，可以在设计器里去掉图标。([#129](https://github.com/TyControls/TyControls/issues/129))

### 变更

- 边框、圆角填充和滚动条滑块落在整像素上，所有带边框的控件都有像素变化：直边变细、变实。([#196](https://github.com/TyControls/TyControls/issues/196))
- Windows 上的英文和 LCL、普通 GDI 程序逐像素一致（中文本来就一致）。英文标题会略窄，`AutoSize` 的控件可能差几个像素。([#199](https://github.com/TyControls/TyControls/issues/199))
- 表格的默认表头改成浅色带和常规字重，各内置皮肤有了自己的表格外观。([#197](https://github.com/TyControls/TyControls/issues/197))
- 展开、下拉和子菜单的箭头统一成一种形状，大小和颜色可以用主题设置。([#100](https://github.com/TyControls/TyControls/issues/100))
- 文本字段的文字离左边框更远，和右边的下拉箭头对称。([#103](https://github.com/TyControls/TyControls/issues/103))
- `TTyRibbonQuickAccess` 的 `Indent` 和 `Spacing` 生效了。默认值下按钮右移 3 px，间距多 2 px。([#117](https://github.com/TyControls/TyControls/issues/117))
- `TTyCheckBox`、`TTyRadioButton` 的 `OnClick` 和 LCL 一样在 `Checked` 变化时触发（代码改也算），点已选中的单选按钮不触发；`TTyRadioGroup.OnClick` 在 `ItemIndex` 变化时触发。([#188](https://github.com/TyControls/TyControls/issues/188))
- `TTyMaskEdit` 的 `#` 和 LCL 一样，是可省略的数字或正负号。2.x 写的 `##` 现在是可选的，要必填请改成 `00`。([#193](https://github.com/TyControls/TyControls/issues/193))
- 用标题栏按钮最大化的 `TTyForm`，`WindowState` 是 `wsMaximized`，也会触发 `OnWindowStateChange`。([#193](https://github.com/TyControls/TyControls/issues/193))
- `TTyEdit`、`TTyMemo`：代码赋值或窗体载入的文字是撤销的起点，Ctrl+Z 不会把预填的内容撤空。([#156](https://github.com/TyControls/TyControls/issues/156))
- `TTyDateTimePicker`：下拉日历里用方向键移动不再立刻改值，点日期或按回车才改，之后按 Esc 仍回到选定前。`MinDate`、`MaxDate` 按日期限制，`MaxDate` 当天的时间不再变成 00:00。([#160](https://github.com/TyControls/TyControls/issues/160))
- 菜单：比工作区高的菜单可以滚动；`AutoLineReduction`（默认）不画两头和连着的分隔线，Lazarus 3.x 没有这个属性，总是去掉；打开子菜单会触发该项的 `OnClick`。([#175](https://github.com/TyControls/TyControls/issues/175))
- `TTyRibbon`：KeyTips 改为单独点一下 Alt 显示和收起，和 Office 相同，不再改动窗体的 `KeyPreview` 和 `OnKeyDown`；File 标签也有 KeyTip。([#177](https://github.com/TyControls/TyControls/issues/177))
- `TTyBalloonHint`、`TTyNotification` 弹出时不抢键盘焦点。([#178](https://github.com/TyControls/TyControls/issues/178))
- `TTyRating.Value` 取整到整星（`AllowHalf` 时到半星），半颗往上进：2.5 星是 3。([#181](https://github.com/TyControls/TyControls/issues/181))
- `TTyComboBox` 只占一个 Tab 位；打开的下拉列表里 ↑↓ 移动高亮，Enter、Tab、F4 选定，Esc 不选。([#161](https://github.com/TyControls/TyControls/issues/161))
- 表格的 `goTabs` 下，Tab 到最后一格（Shift+Tab 到第一格）会离开表格，和 LCL 一样。([#139](https://github.com/TyControls/TyControls/issues/139))
- 不能起作用的属性在设计器里隐藏：数值框的 `CharCase`，只能选的组合框的 `MaxLength`、`CharCase`、`ReadOnly`，外壳视图的 `Items` 等，文本输入的 `ChildSizing`，`TTyFilterComboBox`、`TTyShellComboBox` 自动生成的 `Items`。写过这些属性的窗体仍能打开。([#130](https://github.com/TyControls/TyControls/issues/130)、[#163](https://github.com/TyControls/TyControls/issues/163)、[#167](https://github.com/TyControls/TyControls/issues/167)、[#192](https://github.com/TyControls/TyControls/issues/192))
- 用 3.0.4 保存的窗体，如果 `TTyValueListEditor` 有行、`TTyFontListBox` 选了字体或标题栏钉了按钮宽度，在更早的 3.0.x 里可能打不开或读不回。([#152](https://github.com/TyControls/TyControls/issues/152)、[#167](https://github.com/TyControls/TyControls/issues/167))

### 修复

- 释放图像列表、滚动框的内容、功能区分组或酷栏带的控件后崩溃。([#136](https://github.com/TyControls/TyControls/issues/136))
- 单击途中改 `Items`，或改掉控件还握着的节点、行时崩溃（单选组、复选组、树形选择、树、多行文本框）。([#137](https://github.com/TyControls/TyControls/issues/137))
- `ValueFormat` 没有浮点格式符时，仪表和进度类控件每次绘制都抛异常。([#138](https://github.com/TyControls/TyControls/issues/138))
- `TTyTrackBar` 范围很大且 `Frequency` 为 1 时绘制卡死。([#187](https://github.com/TyControls/TyControls/issues/187))
- 排序、筛选、分组或有隐藏行的表格里，方向键、翻页、回车和填充柄落到错误的行；Ctrl+Home、Ctrl+End 不到首尾行；编辑时 Tab 和回车不到下一格。([#139](https://github.com/TyControls/TyControls/issues/139))
- 表格的剪切、编辑器和 `Cells` 写入丢失或改动数据：Ctrl+X 清掉没复制的格子，打开编辑器不改也会重写单元格，写越界的 `Cells` 不报错。([#140](https://github.com/TyControls/TyControls/issues/140))
- 项目变化时，列表视图、树、外壳列表的选择和用户的改动丢失或挪到别的行。([#141](https://github.com/TyControls/TyControls/issues/141))
- 设计器里设的值在重开窗体后丢失或改变（`Cursor`、`Alignment`、`ExpandedHeight`、多选的选择、列的 `Position` 和 `Width` 等）。([#108](https://github.com/TyControls/TyControls/issues/108)、[#152](https://github.com/TyControls/TyControls/issues/152))
- 控件的 `Font.Size`、容器的 `Font` 对子控件不起作用，总是主题优先。([#112](https://github.com/TyControls/TyControls/issues/112))
- 列表行、表格单元格、标签页、表头、分段控件、仪表和图表里的文字不跟控件的 `Font` 和 `StyleOverride`。([#113](https://github.com/TyControls/TyControls/issues/113))
- `AutoSize := True` 在 67 个控件上不起作用，部分控件换主题后也不重新适配。([#114](https://github.com/TyControls/TyControls/issues/114))
- `BorderWidth` 只在 `TTyPanel` 上起作用。([#115](https://github.com/TyControls/TyControls/issues/115))
- 禁用的控件看起来和可用时一样，禁用容器里的子控件也是。([#118](https://github.com/TyControls/TyControls/issues/118))
- 换主题、字体或 `StyleOverride` 后控件不重新布局。([#146](https://github.com/TyControls/TyControls/issues/146))
- 只写一个属性的追加规则，会抹掉交给内置层的控件的外观。([#106](https://github.com/TyControls/TyControls/issues/106))
- 子控件盖住容器的边框、圆角和分隔线（面板、页控件、卡片、分组框等）。([#133](https://github.com/TyControls/TyControls/issues/133))
- 隐藏页上的控件响应 Alt+键；个别控件的快捷键处理不对。([#142](https://github.com/TyControls/TyControls/issues/142))
- `TabStop = False` 时点击仍拿焦点；菜单栏抢走编辑框的焦点，现在按 F10 打开第一个菜单；部分能拿焦点的控件不响应键盘。([#143](https://github.com/TyControls/TyControls/issues/143))
- 回车和 Esc 被控件吞掉，窗体的默认按钮、取消按钮不响应。([#144](https://github.com/TyControls/TyControls/issues/144))
- 窗体载入和销毁期间触发事件。([#145](https://github.com/TyControls/TyControls/issues/145))
- 鼠标捕获丢失后，拖动仍然继续。([#147](https://github.com/TyControls/TyControls/issues/147))
- 下拉和弹出层只按主显示器定位，在其他显示器上跑到屏幕外。([#148](https://github.com/TyControls/TyControls/issues/148))
- 动画控件隐藏时和在设计器里定时器还在跑；`TTyAnalogClock.Time` 写进窗体文件。([#149](https://github.com/TyControls/TyControls/issues/149))
- 文本输入：AltGr 触发快捷键，波兰语等键盘打不出字；`OnKeyPress` 拦不住输入的字符。([#150](https://github.com/TyControls/TyControls/issues/150))
- 按钮和复选框：按住空格或回车连续点击，快速第二次点击丢失。([#151](https://github.com/TyControls/TyControls/issues/151))
- 从右到左时，下拉、列表行、面板标题、弹出菜单和部分标签不镜像。([#153](https://github.com/TyControls/TyControls/issues/153))
- 控件改写应用设置的 `Cursor`、`Hint` 和 `ShowHint`。([#154](https://github.com/TyControls/TyControls/issues/154))
- `TTyMemo` 的制表符没有宽度，用制表符分隔的文字连在一起；宽度用 `--memo-tab-size` 设置。([#97](https://github.com/TyControls/TyControls/issues/97))
- `TTyMemo` 通过 `Lines` 修改内容不触发 `OnChange`。([#110](https://github.com/TyControls/TyControls/issues/110))
- 数值框能粘贴字母；`TTyEdit.Text :=` 不按 `CharCase` 转换。([#122](https://github.com/TyControls/TyControls/issues/122))
- `TTyEdit`：Shift+Del、Shift+Ins、Ctrl+Ins、Ctrl+Home、Ctrl+End、只读时的撤销、`CharCase`、密码框的复制和剪切等与 LCL 不一致。([#156](https://github.com/TyControls/TyControls/issues/156))
- `TTyMemo` 的 `ClearSelection`、`Clear`、`MaxLength`、PgUp、PgDn、拖选滚动和滚轮行数不对。([#157](https://github.com/TyControls/TyControls/issues/157))
- `TTyMaskEdit` 的剪切、粘贴、`SelText` 和输入法能绕过掩码；校验失败后焦点不回到字段。([#158](https://github.com/TyControls/TyControls/issues/158))
- 数值框：格式不对的文字变成 0，拿到或失去焦点就触发 `OnChange`，只读时按钮、滑块和菜单还能改值。([#159](https://github.com/TyControls/TyControls/issues/159))
- `TTySpinEdit` 的方向键和滚轮从旧值而不是输入的数步进；`TTyUpDown` 输入后点击触发两次 `OnChange`。([#160](https://github.com/TyControls/TyControls/issues/160))
- `TTySpinEdit` 用 Tab 进入后输入，数字加在原值后面，而不是替换。([#189](https://github.com/TyControls/TyControls/issues/189))
- `TTyCalcEdit`、`TTyCalcCurrencyEdit` 不管计算器怎么关闭都写回数值，按 Esc 再点开别处会变成 0。([#191](https://github.com/TyControls/TyControls/issues/191))
- 按钮：代码设的 `Default`、`Cancel` 不生效，默认按钮没有默认外观；`TTySpeedButton` 分组和 `AllowAllUp` 与 LCL 不同；`TTyColorButton` 取消对话框也会关窗体。([#119](https://github.com/TyControls/TyControls/issues/119))
- 组合框：`ItemHeight` 改回 0 不恢复主题行高，`Text :=` 不选中对应项，改选中项的文字会清掉选择，代码设 `Text` 后列表高亮不跟。([#120](https://github.com/TyControls/TyControls/issues/120))
- `TTyColorComboBox` 放在窗体上丢掉“更多…”行，色块属性和 `cbIncludeNone` 不起作用。([#121](https://github.com/TyControls/TyControls/issues/121))
- 组合框的列表键、字段键和事件不对，改项目后选择错位，派生组合框的文字不对。([#161](https://github.com/TyControls/TyControls/issues/161))
- `TTyTreeSelect`、`TTyCascader` 选中后不显示文字，代码 `DropDown` 被防抖挡住。([#162](https://github.com/TyControls/TyControls/issues/162))
- `TTyColorComboBox` 选“更多…”改两次值，`TTyFilterComboBox` 从窗体载入后不筛选，`TTyShellComboBox` 没有 `Directory` 时是空的。([#163](https://github.com/TyControls/TyControls/issues/163))
- 列表视图报表模式的行图标不认 `--listview-text-margin`。([#98](https://github.com/TyControls/TyControls/issues/98))
- 树的主列没有起始留白。([#99](https://github.com/TyControls/TyControls/issues/99))
- 树线穿过展开符。([#101](https://github.com/TyControls/TyControls/issues/101))
- 列表框：多选时 `ItemIndex :=` 不选中，插入、删除后选择错位，`ExtendedSelect = False` 时方向键清掉选择；`TTyOfficeListBox` 能选中标题行。([#123](https://github.com/TyControls/TyControls/issues/123))
- `TTyValueListEditor`：`Sorted` 丢行，`ScrollWidth` 下分隔线和编辑器不跟着滚，编辑时设 `ReadOnly` 仍会提交。([#124](https://github.com/TyControls/TyControls/issues/124))
- `TTyListView` 的 `Header.SortColumn`、`SortDirection`、`AutoSizeIndex` 和 `RowSelect` 不起作用，`MainColumn` 下编辑的仍是第 0 列，`AutoSort` 连项目变化后的排序也关掉了。([#125](https://github.com/TyControls/TyControls/issues/125))
- `TTyTreeView` 改 `EmptyListMessage` 不重画，`Header.AutoSizeIndex` 只在改变大小时生效。([#126](https://github.com/TyControls/TyControls/issues/126))
- 列表视图、树、表格的表头选项（悬停高亮、拖列、点击、排序开关、自动伸缩列、图标、对齐）不起作用；表格表头点击在拖列、点筛选按钮时也触发。([#155](https://github.com/TyControls/TyControls/issues/155))
- 列表框：键盘改选择不触发 `OnClick`，`ItemHeight` 0、键入查找、拖选和横向滚动不对。([#164](https://github.com/TyControls/TyControls/issues/164))
- `TTyListView` 右键不选中，分组视图悬停错行，剪切和禁用项的外观、横向滚动、重命名事件不对，外壳树和列表不联动。([#165](https://github.com/TyControls/TyControls/issues/165))
- `TTyTreeView`：Insert 键折叠节点，展开后不按表头排序，`OnPaintText` 改字体不生效，双击展开符多切一次。([#166](https://github.com/TyControls/TyControls/issues/166))
- `TTyValueListEditor` 的行重开窗体后丢失；`TTyTransfer` 移动时丢 `Objects`；`TTyListGroupPanel` 点已选项不通知。([#167](https://github.com/TyControls/TyControls/issues/167))
- `TTyDrawGrid` 的 `OnClickCell`、`OnRightClickCell`、`OnCellButtonClick` 和 `OnHeaderRightClick` 不触发。([#109](https://github.com/TyControls/TyControls/issues/109))
- `TTyStringGrid`、`TTyDrawGrid` 拖动列后屏幕上列不动。([#111](https://github.com/TyControls/TyControls/issues/111))
- 表格的 `MainColumn`、`AutoSizeIndex`、`IndicatorWidth`、`ShowIndicator`、`HeaderGroups`、`DefaultColWidth`、排序和列宽限制不起作用或不更新。([#127](https://github.com/TyControls/TyControls/issues/127))
- 表格的双击、键盘选择、`OnScrollHint`、`OnEditChange`、`OnCanEditCell`、`OnCanSort` 和结束改尺寸的事件触发不对。([#168](https://github.com/TyControls/TyControls/issues/168))
- 表格插删列、换行后排序键、光标和表头分组错位；排序设置、汇总、查找替换、CSV 载入、筛选行 Esc、Delete、`UndoLimit` 不对。([#169](https://github.com/TyControls/TyControls/issues/169))
- 表格只读勾选格显示成 1，`FixedRows` 滚动范围算两次，横向滚轮不对，运行时改列颜色不重画。([#170](https://github.com/TyControls/TyControls/issues/170))
- 表格文字和其他控件不一致：深色主题下偏粗，浅色主题下偏细，也没有 ClearType。([#198](https://github.com/TyControls/TyControls/issues/198))
- `TTyExPanel`、`TTyPaintPanel` 的标题不认 `Alignment`、`VerticalAlignment`、`WordWrap` 和 `ShowAccelChar`。([#116](https://github.com/TyControls/TyControls/issues/116))
- `TTyStatusBar` 不画 `SimpleText`，`TTyCoolBar` 没有控件的带不占位，`TTyListGroupPanel` 的行高总被主题盖过，`TTyImageView` 的缩放限制不生效。([#128](https://github.com/TyControls/TyControls/issues/128))
- `TTyCoolBar` 竖排的带都排成 `BandHeight` 长。([#131](https://github.com/TyControls/TyControls/issues/131))
- `TTyCoolBar` 的带标题（`ShowText`）画不出来。([#132](https://github.com/TyControls/TyControls/issues/132))
- 单选组、复选组和按钮组改 `Items` 后选择跑到别的项；按钮组多选时的 `ItemIndex` 不对；单选按钮换组不更新。([#171](https://github.com/TyControls/TyControls/issues/171))
- 复选框、单选按钮、开关和快捷按钮不跟 Action 的 `Checked`、`GroupIndex`；开关不显示 Action 的标题。([#172](https://github.com/TyControls/TyControls/issues/172))
- 页控件挪页后活动页变了，切页后焦点丢失，侧边和多行标签不重排，`ActivePage := nil` 不对；标签集删掉选中标签不通知。([#173](https://github.com/TyControls/TyControls/issues/173))
- `TTyExPanel` 折叠后子控件仍在 Tab 顺序里；分组框 `Text` 是控件名；卡片悬停、分隔条拖动范围、网格面板、相对面板和滚动框换控制器不对。([#174](https://github.com/TyControls/TyControls/issues/174))
- macOS：模态对话框里打开的下拉、菜单和弹出框显示在对话框后面。([#104](https://github.com/TyControls/TyControls/issues/104))
- 菜单栏更新不及时，菜单的 Action 和 `Close` 不对。([#175](https://github.com/TyControls/TyControls/issues/175))
- 菜单 `BannerCaption` 的竖排文字没有居中，还被截掉一部分。([#201](https://github.com/TyControls/TyControls/issues/201))
- `TTyToolBarEx` 重新显示应用隐藏的按钮、行高裁切；工具按钮下拉菜单、状态栏尺寸手柄不对；控制条和酷栏取控件名作标题，酷栏的带宽限制不生效。([#176](https://github.com/TyControls/TyControls/issues/176))
- 功能区的图库内联行看不到弹出里选中的项，后台视图的方向键不对，应用菜单丢子菜单。([#177](https://github.com/TyControls/TyControls/issues/177))
- 提示窗不按 `MaxWidth` 折行，也不按所在显示器的 DPI。([#178](https://github.com/TyControls/TyControls/issues/178))
- `TTyBalloonHint`、`TTyPopover` 的箭头滑进圆角。([#134](https://github.com/TyControls/TyControls/issues/134))
- `TTyBalloonHint.Controller` 只管尺寸，不管绘制。([#135](https://github.com/TyControls/TyControls/issues/135))
- 对话框：回车先被对话框截走，多行输入框换不了行，焦点在“否”“取消”上按回车返回默认按钮的结果；查找、替换事件和进度不对；打开、保存对话框取消也问 `OnCanClose`，`FilterIndex` 不回传；选目录、选值对话框没选也能确定。([#179](https://github.com/TyControls/TyControls/issues/179))
- 滚动条按住按钮不连发，不发滚动结束事件，`Kind` 换向不换宽高；滚动条和滑块条垂直于主轴的方向键漏给窗体；日历各视图的方向键、`MinDate` 晚于 `MaxDate`、明度条越界和计算器的焦点不对。([#180](https://github.com/TyControls/TyControls/issues/180))
- 仪表 `Min`、`Max` 变了 `Value` 不夹；电平条段数、迷你图末点、饼图图例不对；`TTyHtmlLabel` 中日韩文字不折行；发光和投影标签被裁；图片、徽标、链接标签的若干问题。([#181](https://github.com/TyControls/TyControls/issues/181))
- `TTyCalendar` 和下拉日历的翻月箭头换成全库统一的箭头。([#194](https://github.com/TyControls/TyControls/issues/194))
- `TTyValueListEditor`：`OnEditingDone` 在编辑开始时触发；补上 Ctrl+Enter 打开对话框、Alt+左右展开收起；点 … 按钮一次就打开。([#195](https://github.com/TyControls/TyControls/issues/195))
- 滚动条和带边框的控件发虚：边框和圆角填充压在两个像素上。([#196](https://github.com/TyControls/TyControls/issues/196))
- 表头和行底色盖住表格、列表的外框；鼠标在表格上时整条表头变成悬停色；选区外框被表格线压住。([#197](https://github.com/TyControls/TyControls/issues/197))
- Windows 上没有底色的控件（标签、链接等）文字没有 ClearType，比其他控件偏软。([#200](https://github.com/TyControls/TyControls/issues/200))
- 展开、下拉和子菜单的箭头形状不对、过大、发虚；下拉字段的箭头离右边框太近，第二笔被截短。([#100](https://github.com/TyControls/TyControls/issues/100)、[#102](https://github.com/TyControls/TyControls/issues/102))
- 设计器里关掉标题栏的一个按钮，隐藏的是它旁边那个。([#105](https://github.com/TyControls/TyControls/issues/105))

### 性能

- Windows 上文字多的界面重绘更快：不再每段文字都向系统查询 ClearType 设置。([#107](https://github.com/TyControls/TyControls/issues/107))

## [3.0.3] — 2026-10-20

3.0 的修复版，主要针对 macOS：Retina 屏上清晰显示、窗口改用系统框架、用 Lazarus 3.x 编译 macOS 版。

### 变更

- macOS 上 `TTyForm` 的窗口改用系统的窗口框架：圆角、阴影、红黄绿按钮、拖边缩放、拖到屏幕边平铺和缩放都由系统负责。想用标题栏自绘的按钮，把 `TTyTitleBar.MacTrafficLights` 设为 False。([#80](https://github.com/TyControls/TyControls/issues/80)、[#89](https://github.com/TyControls/TyControls/issues/89))
- macOS 的 Retina 屏上，`TTyPainter` 的图层是控件尺寸的 2 倍。在 `OnPaintSurface`、`OnDrawCell` 等事件里直接操作 `Bitmap`（`FillRect`、`PutImage` 等）的代码，要用 `Dev()` 把控件坐标换成图层像素，见[事件文档](docs/events.md#在-retina-屏上直接画图层)；设 `TyDeviceScaleRendering := False` 可以整体退回 1 倍绘制。Windows 和 Linux 不受影响。([#83](https://github.com/TyControls/TyControls/issues/83))
- Online Package Manager 里不再把 GTK3 列为支持的界面库：LCL-GTK3 目前问题较多，库层无法全部绕过。从源码用 GTK3 编译仍然可以，已知问题见 [docs/known-issues.md](docs/known-issues.md)。([#95](https://github.com/TyControls/TyControls/issues/95))

### 修复

- macOS 的 Retina 屏上文字和图形发虚。([#83](https://github.com/TyControls/TyControls/issues/83)、[#93](https://github.com/TyControls/TyControls/issues/93))
- macOS 上深色文字偏粗。([#91](https://github.com/TyControls/TyControls/issues/91))
- Windows 上控件的文字比系统自己的文字发灰、发虚。([#90](https://github.com/TyControls/TyControls/issues/90))
- 控件的 `Font` 设了字体名、粗体、斜体、下划线、删除线或颜色后不起作用（`ParentFont` 为 False 时）。现在这些设置叠在主题样式上，`StyleOverride` 仍然优先。([#92](https://github.com/TyControls/TyControls/issues/92))
- `TTyForm` 的 `Menu` 指向 `TMainMenu` 时，Windows 上多出一条原生菜单栏，窗口也高出一截。现在 `TTyForm` 不再使用继承来的 `Menu`：对象检查器里不显示，放 `TMainMenu` 时设计器也不自动设它，已经设了的会被移出，快捷键照常有效。窗口里的菜单请用 `TTyMenuBar` 加窗体的 `MenuBar`。([#78](https://github.com/TyControls/TyControls/issues/78))
- `TTyTrackEdit` 的滑块和 `TTyComboEdit`、`TTyURLEdit`、`TTyCalcEdit` 等的按钮上，指针显示为文字输入的 I 形。([#84](https://github.com/TyControls/TyControls/issues/84))
- 表格滚动后左边框缺一截。([#86](https://github.com/TyControls/TyControls/issues/86))
- `TTyMemo` 关闭 `WordWrap` 时，含阿拉伯文、天城文、组合符号等需要整串排版的文字的行，水平滚动可能到不了行尾。([#77](https://github.com/TyControls/TyControls/issues/77))
- 用 Lazarus 3.x 编译 macOS 版失败，从源码编译库的项目也一样。([#81](https://github.com/TyControls/TyControls/issues/81)、[#88](https://github.com/TyControls/TyControls/issues/88))
- macOS 上有几个示例编译时报 FPC 内部错误（DWARF3）。([#87](https://github.com/TyControls/TyControls/issues/87))
- 用 Lazarus 正式版（4.99 以前）编译 GTK3 版失败。([#82](https://github.com/TyControls/TyControls/issues/82))

## [3.0.2] — 2026-10-13

3.0 的修复版。

### 变更

- 独立的 `TTyScrollBar` 默认不再获得键盘焦点:`TabStop` 默认改为 False,不进 Tab 顺序,点击也不获焦;设 `TabStop := True` 可恢复原来的行为(Tab 顺序、点击获焦、方向键和翻页键)。([#56](https://github.com/TyControls/TyControls/issues/56))

### 修复

- 内置皮肤只改了按钮、输入框等少数控件的样子,标签页、表格、列表、树、菜单、滚动条等仍是默认主题的圆角形状。([#47](https://github.com/TyControls/TyControls/issues/47))
- `TTyPageControl` 和 `TTyTabSet` 的标签在下方、左侧或右侧时,圆角仍在上边。([#45](https://github.com/TyControls/TyControls/issues/45))
- 只有两个色标的 `linear-gradient` 忽略色标位置。([#49](https://github.com/TyControls/TyControls/issues/49))
- 标题栏的标题左对齐时,窗口拉宽后标题跳到后面的控件右边。([#50](https://github.com/TyControls/TyControls/issues/50))
- `TTyRibbonQuickAccess.AddButton` 加的按钮顺序是反的,最后加的排在最左边。([#51](https://github.com/TyControls/TyControls/issues/51))
- `TTyStringGrid` 选中单元格的文字仍是普通的深色,强调色较深时看不清。([#46](https://github.com/TyControls/TyControls/issues/46))
- `TTyStringGrid` 编辑单元格时滚动表格或改列宽、行高,编辑框不跟着格子走;值没通过 `OnValidateCell` 时点列头排序,这个值被直接丢掉。([#48](https://github.com/TyControls/TyControls/issues/48))
- `TTyStringGrid` 编辑单元格或列头筛选框时按 ↑/↓,键盘焦点跑到滚动条上。([#52](https://github.com/TyControls/TyControls/issues/52))
- `TTyStringGrid` 的 PageUp/PageDown 一次固定移 10 行,而不是一页。([#57](https://github.com/TyControls/TyControls/issues/57))
- `TTyStringGrid` 的下拉列表格按 ↑/↓ 后焦点离开表格,格子的值还被换成下一项。([#59](https://github.com/TyControls/TyControls/issues/59))
- `TTyStringGrid` 整行选择或选中一片区域时,看不出光标在哪一格。([#60](https://github.com/TyControls/TyControls/issues/60))
- `TTyStringGrid`、`TTyDrawGrid` 的 `OnMouseWheel`、`OnMouseWheelUp`、`OnMouseWheelDown` 从不触发;`TTyImageView` 载入图片后也是这样。([#62](https://github.com/TyControls/TyControls/issues/62))
- 在 `TTyStringGrid` 的单元格上直接打字,除文本格外,数字、多行、计算器、掩码、日期和下拉列表格都丢掉第一个键。([#64](https://github.com/TyControls/TyControls/issues/64))
- `TTyStringGrid` 数字格里打的数字在结束编辑时丢失。([#66](https://github.com/TyControls/TyControls/issues/66))
- `TTyStringGrid` 的掩码格结束编辑时报错,没填满的值(包括没改过的原值)也照样写进单元格;现在会拦下并提示,只能按 Esc 放弃。([#67](https://github.com/TyControls/TyControls/issues/67)、[#69](https://github.com/TyControls/TyControls/issues/69))
- 通过 `Index` 移动的表格列(比如在集合编辑器里上移、下移),单元格不跟着移动,下次载入又回到原来的顺序。([#70](https://github.com/TyControls/TyControls/issues/70))
- `TTyTreeView` 没开 `toFullRowSelect` 时,选中节点仍整行高亮,盖住展开按钮和树线;现在只高亮标题文字。([#71](https://github.com/TyControls/TyControls/issues/71))
- 多选的 `TTyTreeView` 里,PgUp/PgDn、←/→、键入查找、点缩进区和右键只移动焦点而不更新选择,`SelectedCount` 也会算错;Shift 只在 ↑/↓ 时扩展选区。([#72](https://github.com/TyControls/TyControls/issues/72))
- `TTyTreeView` 的 `toAutoTristateTracking` 不管之后才建出来的子节点,也不响应代码里设置的 `CheckState`、`Checked`。([#73](https://github.com/TyControls/TyControls/issues/73))
- 单选的 `TTyTreeView` 调用 `SelectAll` 会选中所有节点。([#74](https://github.com/TyControls/TyControls/issues/74))
- `TTyTreeView` 已有节点的行高不随 `DefaultNodeHeight`、密度或 `toVariableNodeHeight` 的改变而变化。([#75](https://github.com/TyControls/TyControls/issues/75))
- `TTyTreeView` 各行高度不同时,PgUp/PgDn 一次会跳过好几页。([#76](https://github.com/TyControls/TyControls/issues/76))
- `TTyListView` 的重命名编辑框一打开就关闭。([#54](https://github.com/TyControls/TyControls/issues/54))
- 表格、列表框、列表视图、树、`TTyMemo` 和滚动框自带的滚动条能获得键盘焦点,点一下宿主控件就丢了焦点。([#55](https://github.com/TyControls/TyControls/issues/55))
- `TTyMemo.Text` 读出来多一个末尾换行;`Lines.LoadFromFile` 后马上 `SaveToFile`,文件的末尾换行和换行风格都会变。([#58](https://github.com/TyControls/TyControls/issues/58))
- `TTyImageView` 的滚轮缩放不以光标为中心;`TTyCascader` 的下拉面板里滚轮不滚动。([#63](https://github.com/TyControls/TyControls/issues/63))
- `TTyValueListEditor` 颜色下拉的「更多…」和取色对话框标题、`TTyRibbon` 溢出按钮的提示在非中文界面下仍显示中文。([#68](https://github.com/TyControls/TyControls/issues/68))

### 性能

- `TTyMemo` 关闭 `WordWrap` 时载入大段文本快得多:5.7 万行从约 50 秒降到不到半秒。([#77](https://github.com/TyControls/TyControls/issues/77))

## [3.0.1] — 2026-10-07

3.0 的修复版。

### 新增

- `TTySpinEdit` / `TTyFloatSpinEdit` 的上下按钮:指针移上去变成箭头,悬停和按下时高亮,按住连续步进。([#12](https://github.com/TyControls/TyControls/issues/12))
- `TTyFindDialog` / `TTyReplaceDialog` 的 `OnHelpClicked` 事件:`Options` 含 `frShowHelp` 时显示帮助按钮,点击触发该事件。([#30](https://github.com/TyControls/TyControls/issues/30))

### 变更

- `TTyColorButton.DialogCaption` 和 `TTyColorComboBox.MoreCaption` 默认为空,表示使用库自带、随程序语言翻译的文字;实际显示的文字由新增的 `DialogTitle`、`MoreText` 返回。([#41](https://github.com/TyControls/TyControls/issues/41))
- `TTyColorBox` / `TTyColorListBox` 的 `Items` 不再写入窗体文件,读取后按 `Style` 重建;自定义调色板请用 `cbCustomColors` 加 `OnGetColors`,或在运行时 `AddColor`。([#20](https://github.com/TyControls/TyControls/issues/20))
- `TTyFontComboBox` / `TTyFontListBox` 的 `Items` 不再写入窗体文件,读取后按本机字体重新填充。([#26](https://github.com/TyControls/TyControls/issues/26))
- 内置主题的 `TyEdit.embedded` 内距改为 0;自定义主题如果定义了它,也要加上 `padding: 0`。([#39](https://github.com/TyControls/TyControls/issues/39))

### 修复

- 在 Lazarus 3.x 上编译失败。([#3](https://github.com/TyControls/TyControls/issues/3))
- 用「TyControls Application」模板新建的项目,运行时看不到设计器里选的内置主题;3.0.0 建的项目需按 issue 里的说明手动加两行。([#10](https://github.com/TyControls/TyControls/issues/10))
- `TTyCheckBox`、`TTyRadioButton`、`TTyTag`、`TTyLabel`、`TTyColorButton` 开启 `AutoSize` 时宽度偏窄,标题末尾被省略或切掉。([#11](https://github.com/TyControls/TyControls/issues/11))
- `TTyFloatSpinEdit` 的上下按钮比 `TTySpinEdit` 的小。([#17](https://github.com/TyControls/TyControls/issues/17))
- 可编辑的 `TTyComboBox` 在默认高度下切掉 g、y、p 等字母的下半部,文字也比不可编辑时偏右。([#39](https://github.com/TyControls/TyControls/issues/39))
- 可编辑的 `TTyComboBox` 在代码里设置 `ItemIndex` 后输入框是空的,从列表里再选这一项也不显示。([#43](https://github.com/TyControls/TyControls/issues/43))
- 只读的 `TTyDateTimePicker` 仍能通过下拉日历改值。([#35](https://github.com/TyControls/TyControls/issues/35))
- `TTyCurrencyEdit` 的货币符号带点或数字(`Fr.`、`kr.`、`US$1`)时,值变成 0 或被改错。([#38](https://github.com/TyControls/TyControls/issues/38))
- `TTyTreeView` 滚动后,行会画到表头上,最后几行也滚不到。([#19](https://github.com/TyControls/TyControls/issues/19))
- 很长的文字(如几百行)需要省略显示时几乎卡死;多行文字放在单行位置时只显示第一行。([#18](https://github.com/TyControls/TyControls/issues/18))
- `TTyStringGrid` 每个实例释放时泄漏两个字符串列表。([#16](https://github.com/TyControls/TyControls/issues/16))
- 窗体打开时释放 `TTyCoolBar` 会访问违例。([#15](https://github.com/TyControls/TyControls/issues/15))
- 从窗体文件读回的 `TTyColorBox` / `TTyColorListBox` 色块全黑,选中的颜色丢失。([#20](https://github.com/TyControls/TyControls/issues/20))
- `TTyFontComboBox` / `TTyFontListBox` 把本机的全部字体写进窗体文件,换台机器打开时列出的仍是原机器的字体。([#26](https://github.com/TyControls/TyControls/issues/26))
- 字体下拉框、字体列表框和字体对话框在 Windows 上把中日韩字体各列两遍,其中以 `@` 开头的竖排别名画出的字是横躺的。([#31](https://github.com/TyControls/TyControls/issues/31))
- `TTyRibbon` / `TTyPageControl`:移走的页面,或由别的所有者释放的页面,仍留在页面列表里。([#21](https://github.com/TyControls/TyControls/issues/21))
- 最小化状态下保存的 `TTyRibbon`,读回后展开只剩标签栏。([#23](https://github.com/TyControls/TyControls/issues/23))
- `TTyForm` 的内容面板改名后,读回窗体时找不到它。([#22](https://github.com/TyControls/TyControls/issues/22))
- 释放 `TTyCharImage` / `TTyRibbonGallery` 后,再修改它用过的图标字体会访问违例。([#24](https://github.com/TyControls/TyControls/issues/24))
- 提示、气泡提示、弹出菜单、表格和原生样式器引用的组件在别的窗体上被释放后,它们仍指向已释放的对象。([#25](https://github.com/TyControls/TyControls/issues/25))
- 文件对话框不检查 `fdoPathMustExist`,`fdoFileMustExist` 也只对打开对话框的一个文件名检查。([#29](https://github.com/TyControls/TyControls/issues/29))
- 文件对话框先问 `OnCanClose` 再检查文件名,`OnCanClose` 同意后对话框仍可能不关闭。([#32](https://github.com/TyControls/TyControls/issues/32))
- `TTyFindDialog` / `TTyReplaceDialog` 的 `frHide*`、`frDisable*` 和 `frShowHelp` 选项不起作用。([#30](https://github.com/TyControls/TyControls/issues/30))
- `Description`、`Prompt`、`EmptyText` 等一批文字属性在翻译后的程序里不被翻译。([#33](https://github.com/TyControls/TyControls/issues/33))
- `TTyColorButton` 取色对话框的标题和 `TTyColorComboBox` 的「更多…」行在翻译后的程序里仍是英文。([#41](https://github.com/TyControls/TyControls/issues/41))
- 中文界面下,主题写错时的提示是英文,字体对话框的预览里没有汉字。([#44](https://github.com/TyControls/TyControls/issues/44))
- 渐变和九宫格背景有几个字段未初始化:同一条规则两次解析的结果可能不同,只写了 `glass-blur` 的毛玻璃会染上随机颜色。([#40](https://github.com/TyControls/TyControls/issues/40))
- `.tycss` 里 `glass-tint` 写在 `background` 前面,或者后续规则、`StyleOverride` 只改背景时,毛玻璃丢失着色。([#42](https://github.com/TyControls/TyControls/issues/42))
- tycss 参考文档里 `padding`、`alpha()` 和渐变色标的说明与实际不符。([#13](https://github.com/TyControls/TyControls/issues/13))

## [3.0.0] — 2026-09-30

TyControls 3.0 正式版。与 RC3 相比只有下面几处改动;从 2.2 到 3.0 的全部变化见 3.0.0-Beta 至 3.0.0-RC3 各节。

### 新增

- 图库([docs/gallery.md](docs/gallery.md)):每个示例每个标签页的亮色、暗色截图,以及全部内置主题的对照。

### 修复

- Windows 上 ClearType 对比度不是默认值时,暗色主题里的浅色文字比系统自己画的偏淡。
- grid 示例的标签页标题丢了 `&`。

### 性能

- Windows 上绘制文字更快:表格、备忘录这类文字多的控件,首次绘制时间少了约三分之一。

## [3.0.0-RC3] — 2026-09-28

修复高 DPI 缩放(150%、175%)下的一批布局错误([#2](https://github.com/TyControls/TyControls/issues/2))和 Windows 上的文字发虚。本版仍是候选版:若之后没有新问题,将以此内容转为 3.0.0 正式版。

### 变更

- Windows 上文字按整像素排字:没有独立粗体字形的中文字体里,粗体每个字宽 1 像素,写死宽度的按钮可能需要加宽或打开 `AutoSize`。

### 修复

- Windows 上所有控件的文字比系统自己画的发虚、偏淡;现在与系统的 ClearType 同样清晰、同样粗细,且不带彩边。
- 150%、175% 缩放下文字按两倍的 DPI 测量:标签行距过大、提前折行,按钮等控件比设计尺寸更高更宽,成排的按钮互相重叠;代码创建的控件同样受影响。
- 高 DPI 下开了 `AutoSize` 的控件只缩放一个方向:按钮的高度、折行标签的宽度停在 100%,标签折成两倍的行数。
- 工具栏的 `Indent` / `ButtonSpacing` / `ButtonHeight` / `ButtonWidth`、`TTyToolBarEx` 的溢出按钮与弹出栏、工具组面板、网格面板和相对面板的 `Spacing`、状态栏面板的 `Width`、分隔条的 `MinSize` 在高 DPI 下不缩放,子控件挤在一起或互相压住。
- `TTyCoolBar`:高 DPI 下一碰抓手,带宽就缩回 100% 时的数值;拖动时分隔线跟不上指针;`AutoMaxWidth` 在内容一半多的宽度就卡住。
- 内置对话框在高 DPI 下边距、列宽和间距停在 100%:文件对话框的导航按钮压在文件列表上,字体对话框的复选框压在颜色按钮上,编辑器的按钮超出窗口,消息折成一半宽。
- `TTyStringGrid`:高 DPI 下列筛选下拉面板不缩放;现代密度下筛选行的编辑框盖在列头文字上。
- `TTyShellListView` 在高 DPI 下第一列占掉大半,后两列被挤出视区。
- 高 DPI 下仪表盘和环形进度的中心数字过大、超出圆环;日历的今日圈、颜色格的选中圈、列表视图的排序箭头、功能区的按键提示、状态栏的抓手、树的单选标记画得过粗过大。
- 窗口边缘的缩放区、手动缩放的最小尺寸、标题栏拖动的起始距离、三击和日期选择器复选框的判定容差,在 175% 下只有 100% 时的一半多。

## [3.0.0-RC2] — 2026-09-27

RC 之后收到的问题已全部处理。本版仍是候选版:若之后没有新问题,将以此内容转为 3.0.0 正式版。

### 新增

- `TTyStringGrid` 录入校验:`OnValidateCell` 否决后编辑框留在原格不放行,直到改对或按 `Esc` 放弃;焦点离开整张表格时由 `OnInvalidEditExit` 决定放弃还是保留编辑,默认放弃。grid 示例的 Events 页有演示。
- `system` 主题在 Qt5 / Qt6 构建上跟随桌面的明暗与强调色;GTK 构建不探测,沿用默认外观。

### 变更

- `TTyTransfer` 中间的移动按钮改画 V 形箭头(`>` / `>>` / `<` / `<<`),双箭头连成一个记号。

### 修复

- Linux 上切换到 `system` 主题报 `List index out of bounds`。
- macOS 上跟随系统外观不再每 750 ms 拉起一个子进程。
- 现代密度及按钮更高的皮肤(如 aero)下,消息框的按钮溢出底部按钮条;文件对话框的导航按钮互相重叠;查找、字体、颜色、路径、图像集合与结构编辑器里按固定步长排布的行裁切或重叠。
- `TTyDateTimePicker` 的下拉日历尺寸写死为经典密度的 240×220,现代密度和高 DPI 下文字拥挤;现在随主题行高。
- `TTySteps` 横向步骤条的标题现在对齐到各自序号的正下方,连接线在序号之间贯通。
- `TTyRibbon` 大按钮块在现代密度下只有一个输入框的高度;现在有自己的主题尺寸 `--ribbon-tile-height`。
- Windows XP:去掉窗口左右下三边的系统蓝框;点开菜单或下拉时主窗口不再闪出系统标题栏。
- `TTyStringGrid` 的微调、滑杆、多行、计算器、选项与日期编辑器现在都能用 `Esc` 放弃编辑(原先只有文本和掩码编辑器可以)。
- 用 `ThemeName` 指定主题的控制器上,`StyleOverride` 清空或换新不生效,切回经典密度后现代密度包仍在。
- `TTySparkline` 最小值为较大正数时基线上浮。
- `TTyStringGrid`:拖列宽时指针滑进表格会选中一大片单元格;按在列分隔线上或双击分隔线会顺带排序。排序改在松开时触发,按在分隔线上、松开在别处或把列拖走都不算点击。
- `TTyTreeView`:双击列头会展开、折叠或编辑上一次点过的节点;列头排序只在同一段上按下并松开时触发。
- 设计器里设 `WindowState = wsMaximized` 运行时不生效(Windows 上可能铺满整屏盖住任务栏,Linux 上完全无效);现在首次显示即按工作区最大化,与标题栏按钮一致。
- 标题栏的 `ShowMinimize` / `ShowMaximize` / `ShowClose` 设为 False 后启动时按钮仍显示;现在与窗体的 `BorderIcons` 各算一道门,任一为否即隐藏,标题栏上的设置不再被覆盖。
- 藏掉最大化按钮后双击标题栏、Windows 贴顶和 Win+↑ 仍能最大化;现在 `Resizable`、`BorderIcons` 含 `biMaximize`、标题栏 `ShowMaximize` 三者任一为否就一并关闭,已最大化的窗口仍可还原。

## [3.0.0-RC] — 2026-08-31

Beta 收到的问题已全部处理,本版是 3.0 的候选发布版。此后 3.0 线只接受缺陷修复(`3.0-fixes` 分支)。

### 新增

- 结构编辑器:`TTyTreeView`、`TTyCascader`、`TTyTreeSelect`、`TTyListGroupPanel` 双击(或右键菜单)打开专用树形编辑器——一棵树编辑整个模型,任意深度增删节点、整块上下移动,选中的节点直接在对象查看器里改属性。
- `TTyTreeSelect` 新增 published `Items`:下拉树可在设计期填好并随 `.lfm` 保存(原先只能代码填充)。
- `TTyListGroupPanel`:设计期 `Groups` 嵌套集合(先建组、组下建条目);`OnItemDblClick` 事件;组与条目新增 `Tag`;整栏收缩为图标轨道(`Collapsed`,可选底部触发带 `ShowCollapseTrigger`)。
- `TTyTabSheet.TabVisible`:隐藏单页的页签而保留页面;全部隐藏配合代码翻页即向导模式。
- `TTyImageCollection` 双击打开 TImageList 式图像管理器:增删、替换、改名、排序、预览。
- `TTyChart` 导出图片:`SaveToFile` / `SaveToStream`,支持 PNG / BMP / JPG / TIFF,可显式指定格式。
- 设计期直接点击页签切页:`TTyPageControl`、`TTyTabSet`、`TTyRibbon`;PageControl 右键新增「Show Page」页面直达菜单。
- 图标浏览器支持连续多选:从图像列表打开时双击即加入并立刻显示角标,窗口保持打开。

### 变更

- 许可证明确为 Modified LGPL-2.1(或更高)附链接例外,与 LCL 一致。
- `TTyLucideImageList` 不再在对象查看器显示与内置图标包无关的 `Collection` / `IconFont`。

### 修复

- 带内边距的主题下,`TTyMemo` 与列表 / 下拉类控件的滚动范围、点击行判定错位,末行显示不全。
- `TTyMemo` 中英混排行现在按 CJK 字符折行,不再只认空格。
- 设计期点击页签后鼠标进入橡皮筋框选状态;切页后对象查看器的 `ActivePageIndex` 不刷新。
- `TTyTabSet` 设计期设置的 `TabIndex` 在运行时丢失。
- `TTyListGroupPanel` 收缩成图标轨道后分组与条目无法区分:组间加分隔线,无图标的行显示标题首字。
- `TTyCascader` 悬停在当前选中项上时错误地盖上悬停底色。

## [3.0.0-Beta] — 2026-08-14

3.0 是第一个正式版本线。本版包含大量新控件与 LCL 兼容性对齐,其中部分变更不向后兼容,升级前请通读「变更」一节。

### 新增

- 数据网格 `TTyStringGrid` / `TTyDrawGrid`:冻结行列、百万行虚拟化、多列排序、条件筛选与内嵌筛选行、多级分组与小计、单元格合并、汇总带、16 种内置编辑器与自定义编辑器接口、逐格样式与边框、树形列、行列拖动重排、版式持久化、CSV 导入导出、与 Excel 互粘、每格 `Objects[]`、`Rows` / `Cols` 的 `TStrings` 视图、撤销 / 重做。
- 14 个现代 UI 控件:`TTyCard`、`TTyTag`、`TTyBadge`、`TTyAlert`、`TTyNotification`、`TTyPopover`、`TTySegmented`、`TTyPagination`、`TTySteps`、`TTyBreadcrumb`、`TTyTransfer`、`TTyTreeSelect`、`TTyCascader`、`TTyEmpty`。
- 新控件 `TTyFloatSpinEdit`(小数微调框)、`TTyLucideImageList`(内置 Lucide 图标的图像列表)、`TTyIconBrowserDialog`(带搜索的图标浏览器)。
- `TTyVirtualImageList` 改为继承 `TCustomImageList`,可直接赋给任何 LCL / 第三方控件。
- 图标可按名字引用:`TTyImage`、表头列、标签页、树节点、`TTyComboBoxEx`、列表视图项新增 `ImageName` 系列属性,重排图像列表不影响取图。
- 所有控件新增 `OnPaint`,在控件绘制完成后追加自绘。
- `TTyForm.StyleOverride`:运行时用一段 CSS 覆盖单个窗体的外观。
- `TTyTreeView` 新增 `Items` 节点集合,设计期可编辑;虚拟模式不受影响。
- 标签条:`TabPosition` 支持上下左右、页签图标、`MultiLine` 多行。
- 下拉框:owner-draw(`csOwnerDrawFixed` 等)、`csSimple` 常驻列表、逐项行高、`ItemHeight` / `TextHint` / `ReadOnly`、可写的 `DroppedDown`、`SelStart` / `SelText`、`OnGetItems` 懒加载;列表框横向滚动(`ScrollWidth`)。
- `TTyToolBar`:`TTyToolButton` 六种按钮样式、`Grouped` 相邻分组、`HotImages` / `DisabledImages`、`ShowCaptions`、`ButtonWidth` / `DropDownWidth` / `List`、`OnPaintButton`、指定换行位置。
- 日期时间选择器:空值支持(`NullInputAllowed` / `NullDate` / `TextForNullDate`)、两位年份按 `CenturyFrom` 展开、`LeadingZeros`、`Esc` 撤销本次编辑、A / P 键设上下午、空格切换勾选框。
- `TTyUpDown`:`Associate` 双向绑定、`OnChanging` / `OnChangingEx` 可否决步进、带方向的 `OnArrowClick`、`MinRepeatInterval`。
- 文本控件:`TTyMemo.Alignment` / `CharCase`、`TTyEdit.EchoMode`、`Modified`、多播 `OnChange`、公开的 `CaretLine` / `CaretCol` / `SetCaret`、无障碍角色声明。
- 形状:`TTyShape` 补齐 LCL 的 15 种形状并支持自定义多边形(`OnShapePoints`)、新增 `OnShapeClick`;`TTyStarShape.PointDown`;`TTyArrow` 三角形箭头。
- `TTyImage`:共享图标集(`Images` / `ImageIndex`)、`StretchInEnabled` / `StretchOutEnabled`、`KeepOriginXWhenClipped` / `KeepOriginYWhenClipped`、`AntialiasingMode`、`OnPictureChanged`。
- `TTyImageCollection.Images` 进入 `.lfm`,设计期可编辑,同名多项构成多分辨率母版。
- 容器停靠:`TTyPanel` / `TTyGroupBox` / `TTyPageControl` / `TTyControlBar` 支持 `DockSite` 与整套停靠事件。
- 滑块刻度(`TickMarks` / `TickStyle` / `Reversed`);进度条 `Step` / `StepIt` / `StepBy`、条上文字、四方向。
- `TTyScrollBar.LiveTracking`;`TTySplitter.AutoSnap`;`TTyPanel.VerticalAlignment`;`TTyDivider.LeftIndent`。
- 状态栏 `AutoHint` 与自绘格(`OnDrawPanel`);菜单栏 `RightJustify`;右键菜单 OwnerDraw 协议、`TrackButton`、`SubMenuImages`、`GlyphShowMode`。
- 网格 `Options` 集合:一处开关约 21 个 LCL 行为旗标。
- 日历、日期框的月份与星期名跟随应用语言。
- 分组控件:`Buttons[]` / `CheckEnabled[]` / `OnItemClick`,方向键可在选项间移动。
- 列表、下拉、勾选、取色控件批量补齐 LCL 成员:三态 `State[]`、`ItemEnabled[]`、可写的 `Colors[]`、`OnSelectionChange`、`ExtendedSelect`、`TTyComboBoxEx.ItemsEx` 设计期可编辑等。
- shell 控件:`Root` / `Path` / `ObjectTypes` / `FileSortType` / `OnAddItem` 等成员补齐;树、列表、过滤下拉可互相关联。
- 值列表:`KeyOptions`、可写的 `Keys[]`。
- 主题:新增语义色 `--success` / `--warning`,角标令牌 `--badge-inset` / `--badge-min-size`。
- 新示例 antdesign:仿 Ant Design Pro 后台,运行时换肤。

### 变更

- `TTyForm` 的可视控件改放在内容容器 `Surface`(`TTyFormSurface`)上,现有窗体需把控件移入 `Surface`;非可视组件与 `TTyDialog` 不受影响。详见 [docs/controls/ttyform.md](docs/controls/ttyform.md)。
- `TTyMaskEdit` 掩码语言改为 LCL / Delphi 语法(`0` / `9` / `L` / `A` / `C` / `H` / `B`、大小写区、`;` 分段);旧语法的 `#` 掩码会抛异常。空掩码框改为显示占位符(`SpaceChar`),`Text` 返回显示串,取值用新增的 `MaskedValue`;失焦自动校验,未填完抛 `ETyMaskError`(`ValidateEdit` 可主动调用);`Text` 赋值与粘贴一样走掩码。
- `TTyMemo.SelStart` / `SelLength` 按完整换行符计数,与 `Text` 的偏移一致。
- `TTyEdit` / `TTyMemo` 的 `ClearSelection` 改为删除选中文本(LCL 语义),原「仅收起选区」改名 `CollapseSelection`。
- `TTyListBox.Items` 类型由 `TStringList` 改为 `TStrings`。
- 所有 `Images` 属性统一为 `TCustomImageList`,同时接受本库矢量列表与普通 LCL 图像列表。
- `TTyVirtualImageList` / `TTyGlyphImageList` 的 `Draw` 改为 LCL 参数顺序 `(Canvas, X, Y, Index, Enabled)`,带尺寸的版本改名 `DrawIndex`;旧的四整数调用会编译失败。
- 数据网格:`VisibleRowCount` 改为视口可容纳的行数(过滤后行数用 `FilteredRowCount`);`ClearRows` / `ClearCols` 改为删除行列(清内容用 `ClearRowContents` / `ClearColContents`);`SaveToStream` / `LoadFromStream` 改存完整版式(CSV 用 `SaveToCSVStream` / `LoadFromCSVStream`);`Selection` 可写;新增的 `Objects` / `Cols` / `Rows` 可能与派生类的同名成员冲突(编译期报重复标识符)。
- `TTyValueListEditor`:`Values` 改为按键名取用(按行号用 `ValueFromIndex`),`ValueOf` 取消;`VisibleRowCount` 改为视口行数(原含义改名 `DisplayRowCount`);`InsertRow` 改为 LCL 签名;`RowCount` 可写。
- `TTyTreeView`:`GetNodeAt(X, Y)` 改为 LCL 含义(原方法改名 `GetNodeAtOffset`);`Selected` 改为返回当前节点(按下标改用 `NodeSelected[]`);`OnDragOver` 等 LCL 拖放事件归还给应用(树内拖动否决改用 `OnNodeDragOver`)。
- `TTyListView` 的 `OnChange` / `OnChanging` / `OnSelectItem` 改为 LCL 签名;重复选中已选中的行不再触发 `OnSelectItem`。
- `TTyScrollBox.ScrollBy` 与 `TTyMemo.ScrollBy` 改为滚动视图 / 文本。
- `TTyImage`:`Proportional` 不再放大图片;`Center` 与 `Transparent` 默认值改为 `False`(与 `TImage` 一致),依赖旧默认值的窗体需显式设置。
- `TTySpinEdit`:`MaxValue` 默认改为 0(不限制);`MinValue = MaxValue` 表示不限;`OnChange` 改为每次键入触发,提交值变化用新增的 `OnValueChange`。
- `TTyDateTimePicker`:`DateTime` 程序赋值不再触发 `OnChange`(旧行为用 `dtpoDoChangeOnSetDateTime`);格式串不再自动翻倍单字母字段;点相邻月灰格会选中并翻月(旧行为用 `dsNoMonthChange`)。
- `TTyCalendar`:`FirstDayOfWeek` 默认跟随系统;`Date` 越界赋值抛异常(需要钳制用 `SetDateClamped`)。
- `TTyCheckGroup.Checked[]` 与 `TTyRadioGroup.ItemIndex` 越界赋值抛异常。
- `TTyCheckGroup` / `TTyRadioGroup` 多列排布默认改为行优先(新属性 `ColumnLayout`,LCL 默认值);单列分组不受影响。
- `TTyToolBar.Indent` 只作用于横向,纵向内距改用新增的 `ContentPadY`。
- shell 控件:`TTyShellListView.Refresh` 改名 `UpdateView`;`TTyShellTreeView.SelectPath` 改为返回 `Boolean` 的函数,`Directory` 赋非法路径抛异常;目录展开默认每次重新读盘(`ecmKeepChildren` 恢复旧行为);`OnGetText` 等 7 个事件槽归还给应用。
- `TTyScrollPanel.AutoScroll` 改名 `AutoPan`。
- `TTyPanel` / `TTyTabSheet` / `TTyDivider` 的 `Caption` 与 `Text` 合一。
- `TTyCheckComboBox`:`Objects[]` 归应用所有;项状态的 `Checked` 改为 `State: TCheckBoxState` 并新增 `Enabled`。
- `TTyColorButton`:新增 LCL 同名同类型的 `ButtonColor` 与 `OnColorChanged`;`OnColorChange` 改为任何改色都触发;`Caption` 解析 `&` 助记符。
- `TTyEdit.PasswordChar := #0` 表示关闭掩码显示。
- `TTyGauge` 不再发布 `Caption`。
- `TTyTabStrip.TabHeight`:负数表示自动高度,0 仍为隐藏标签条。
- `TTyHeaderControl`:三个 section 事件的首参改为 `TTyHeaderControl` 类型;`OnSectionResize` 改为松手时触发一次,拖动过程用新增的 `OnSectionTrack`。
- `TTyUpDown`:`OnArrowClick` 改到值变化之后触发;`Wrap` 改为进位而不是丢弃溢出。
- `TTyTrackBar`:`Frequency` 默认改为 1;`Orientation` 会交换宽高。
- `TTyPaintPanel` 设计期默认尺寸改为 105×105。
- `TTyGlyphLayout` 新增 `glRight` / `glBottom`(追加在末尾);`HasGlyphSource` 改名 `CanShowGlyph` 并转为 public。
- 主题令牌:微调按钮的箭头覆盖令牌由 `--glyph-arrow-up/down` 改名 `--glyph-triangle-up/down`。

### 修复

- 可编辑下拉框不再画双层边框。
- 微调按钮、滚动条端头、标签条滚动键改画实心三角,图标内距过大一并修正。
- 菜单按钮与日期框的下拉标记改与下拉框一致。
- 滑块条:轨道改为居中细槽(新主题键 `TyTrackGroove`),刻度不再压在轨道上。
- 编辑框族尾部小部件与边框的间距统一。
- `window-shadow: false`:阴影真正关闭;失焦不再露出系统经典标题栏;边框可正常拖拽缩放;固定尺寸窗口也有阴影了。
- 250% 缩放下标题栏不再双倍高;最小化 / 最大化 / 关闭按钮描边不再加粗。
- 跨屏 DPI(PerMonitorV2)往返拖动后布局可精确还原。
- aero 主题补上真正的暗色模式;classic 固定为无暗色;15 个内置主题的 danger 按钮全部生效;aero 下窗口化控件四角不再出现黑块。
- 渐变容器上的窗口化控件背景按所在位置取渐变切片,不再是一块突兀的纯色。
- 单选组:点击即获得焦点;行距不再重叠;整组只占一个 Tab 停靠点。
- CoolBar / ToolBarEx / ControlBar:子控件不再擦掉容器边框;CoolBar 抓柄拖动语义对齐原生并支持换序。
- 滚动框:拖动滑块不再闪烁;视口内对齐的子控件跟随滚动。
- 只读网格堵住粘贴、剪切、填充柄三个绕过口;逐格 / 逐列锁定对填充生效;新增 Ctrl+X。
- 网格:粘贴超界自动扩行扩列;CSV 含换行的字段不再串行;排序三角正常显示;分组不再丢排序列;合并区跟随增删行;`hoAutoResize` 与列头图标生效;空值排序位置不随方向翻转。
- 一批「属性面板可设但无效」的成员修复:`TTySplitter.ResizeStyle`、工具条 `ShowCaptions`、树节点 `Ghosted`、右键菜单 `OnPopup` / `Close` / 动态菜单项、`TTyColorButton.Caption`、`TTyScrollBar.LargeChange`、`TTyColorBox.Style`、菜单项 `ShowAlwaysCheckable`、`TTyPanel.BorderWidth`、`ActivePage` 等转为 published。
- 掩码框:粘贴与 `InjectBackspace` / `InjectDelete` 不再绕过掩码;Delete 不再删掉掩码分隔符。
- 菜单:禁用的顶级菜单画灰且不可点;无子项顶级项触发 `OnClick`;菜单项 `Hint` 发布到 `Application.Hint`;`AutoCheck` 项未勾选时画空框;禁用项图标画灰。
- `TTyShape` / `TTyStarShape` 按实际形状判定点击,新增 `PtInShape`。
- 勾选框的本地化真值词实时生效;工具条按钮文字量宽与绘制同源,英文不再截断;Ribbon 的 File 页签可翻译;43 个示例约 740 条文案可翻译。
- 42 个示例补上应用清单(common-controls v6 与 DPI 声明)。
- 速度按钮 `Down := True` 会弹起同组按钮;单选列表框 `ClearSelection` 生效;取色下拉写入调色板外颜色不再追加行;文件树 `ShowHidden` 立即生效;F2 重命名后列表重新读盘;`TTyShellListView.OnCompare` 会被调用;文件大小列单位可翻译。
- 列头:最后一段宽度如实报告(新增 `EffectiveSectionWidth`);段宽约束在四条改宽路径上一致生效;列头图标真正画出。
- 拖动重排标签页不再让页头页体错位;页移到另一个 `TTyPageControl` 后旧容器不再持有它。
- File → New 的 TyControls Dialog 模板不再生成两条标题栏,也不再报 `EClassNotFound`。
- 无边框可缩放窗口右 / 下边缘的细白边消除。
- macOS:中文渲染不再锯齿、不再裁掉下半部分;输入法候选框跟随光标(Edit / Memo)。
- GTK2:容器面板不再显示为黑色;模态对话框可拖动。
- `TTyMemo`:行末退格与末行行首退格后的光标位置正确。

### 性能

- 网格单元格文本跨帧缓存,大表滚动的绘制耗时降至约原来的 1/20。
- 跨屏 DPI 同步耗时减少 42%。

## [2.2.0] — 2026-07-04

一个大型功能版本。主角是**对话框子系统**:为 **TTyForm** 补齐完整的窗口镶边(caption 按钮),
新增 **11 个全自绘对话框组件**及配套全局函数、IDE 集成与独立示例;同时新增**三个小控件**
(三态 CheckBox、可编辑 ComboBox、TTyTabSet),为全部控件补齐 API 文档,并修复大量在真机上
(尤其 Windows 10)才暴露的显示问题。

### 新增 — 对话框

- **TTyForm 窗口镶边** —— 标题栏的最小化 / 最大化 / 关闭按钮现由 `BorderIcons` 统一控制
  (`BorderIcons:=[]` 去掉全部按钮),窗口可否缩放由 `Resizable` 决定;旧的 `ShowMinimize` /
  `ShowMaximize` 属性已移除。
- **11 个全自绘对话框组件** —— 与 LCL 对齐,既可作为组件拖放,也提供全局函数直接调用:
  - **消息框**(`TyShowMessage` / `TyMessageDlg`)—— 完整的按钮组合、结果与类型图标。
  - **输入 / 密码 / 多行文本**(`TyInputQuery` / `TyPasswordQuery` / `TyTextQuery`)。
  - **列表取值**、**文件夹选择**(带新建文件夹、可展开目录树)。
  - **取色器**(HSV + 色相条 + RGB / CMYK / Alpha / Hex)、**字体选择器**(字族 / 字号 / 样式 / 颜色 / 预览)。
  - **查找 / 替换**(无模态,`OnFind` / `OnReplace`)、**进度对话框**(可取消)。
  - 全部对话框都支持 `OnShow` / `OnClose` / `OnCanClose` 事件。
- **IDE 集成** —— 新增 **TyControls Dialogs** 组件面板分组、11 个对话框的调色板图标、File > New 的
  **TyControls Dialog** 模板;设计器中双击任一对话框组件即可预览。
- **示例** —— 新增独立的 **dialogs 示例**演示全部 11 个对话框;主 demo 也加入了对话框网格。

### 新增 — 三个小控件

- **三态 CheckBox** —— `State` / `AllowGrayed`,带灰显(不确定态)。
- **可编辑 ComboBox** —— `csDropDown` 自由输入 + 前缀自动补全。
- **TTyTabSet** —— 纯标签条控件(非页容器)。

### 新增 — 文档

- 为**全部控件补齐逐控件 API 文档**(属性 / 事件 / 状态 / 主题变体 / 代码示例),覆盖此前缺文档的
  TreeView、Calendar、DateTimePicker、Splitter、StatusBar、ToolBar、TabSet、菜单、NativeStyler 等,
  并新增控件文档索引 `docs/controls/`。

### 新增 — 示例整体翻新

- 所有单控件示例统一采用 **TTyForm + TTyTitleBar** 自绘窗框,并更充分地演示各控件特性。
- 新增 7 个专属示例:tabset、calendar、datetimepicker、splitter、statusbar、toolbar、menu;
  `tabcontrol` 示例改用 TTyPageControl + TTyTabSheet。

### 修复

- **Windows 10 窗口发白 / 透明** —— 窗口及容器(对话框、分组框、页签、禁用控件)在 Windows 10 上
  不再透出玻璃或白色,窗口失去焦点时也不再整片变白。
- **禁用控件发虚** —— 禁用状态的控件文字不再发虚、背景不再透白。
- **可缩放窗口侧边竖条** —— 可缩放窗口左右两侧不再出现主题色 / 白色竖条。
- **可编辑 ComboBox 输入** —— 输入时不再丢失焦点或字符,自动补全弹层不再闪烁,点选补全项会填入正确的值。
- **标签滚动箭头** —— 标签过多时,左右滚动箭头不再遮住首 / 尾标签。
- **日期选择器下拉崩溃** —— 使用全局默认主题时,打开日历下拉不再崩溃。
- **进度对话框闪烁** —— 进度对话框的文字与进度条不再闪烁。
- **双击最大化崩溃** —— 多显示器 / 特殊配置下双击标题栏最大化不再崩溃。
- **中文界面** —— 中文系统下消息框按钮显示"确定 / 取消"等,dialogs 与 demo 示例界面跟随系统语言显示中文。
- **示例修复** —— 修复若干示例的启动崩溃与显示问题(radiobutton 启动崩溃、GroupBox 标题遮挡、
  splitter 拖动方向等)。

## [2.1.1] — 2026-06-30

一个修复版本,集中处理 green 图片主题的真机观感,以及 IDE 设计期的若干小问题。

### 修复

- **green 主题** —— 所有容器(toolbar、titlebar、statusbar、panel、groupbox、tab、分隔符、滚动条)
  改为 **100% 透明**,照片背景干净透出,不再有磨砂或纯色填充。
- **TTyForm 玻璃/照片背景** —— 应用主题时即时重建:用 Custom… 选图片主题后背景图**立刻出现**
  (不再需要先最小化/最大化触发);工具栏、状态栏也会采样照片透出。
- **最小化** —— 主窗口最小化到任务栏(而不是缩到屏幕角落的小方块);最小化弹出子窗口不再连累整个应用。
- **TTyToolBar 分隔符** —— 实心主题下与工具栏背景无缝(去掉怪异的填充色块),图片主题下透出照片。
- **IDE 设计器**
  - 切换 **TTyPageControl** 页面后旧页控件不再残留(先置 `csNoDesignVisible` 再改 `Visible`,使可见性即时重算)。
  - **TTyTreeView / TTyListBox / TTyMemo** 的内部子控件(滚动条、TTyTreeView 的内联编辑器)不再在设计器中露出。

## [2.1.0] — 2026-06-30

一个大型功能版本。主角是 **TTyTreeView**(一个 VirtualTreeView 级别的虚拟树),同时新增另外五个控件、
为 **TTyForm** 加入原生窗口缩放与窗口特效,并为整个库加上键盘助记符。

### 新增 — 新控件

- **TTyTreeView** —— 虚拟、数据按需加载的树,可承载百万级节点:
  - 三阶段惰性初始化;增量高度/位置缓存 + 快速命中测试。
  - 多列 + 可拖拽表头 —— 列**调宽**、**重排**、**自动列宽 / 弹性列**。
  - **排序** —— `OnCompareNodes`、点击表头切换升降序(带方向箭头)、惰性感知的归并排序。
  - **复选框** + 三态 + 自动三态传播,以及**单选(radio)**节点。
  - **多选**(Ctrl / Shift / Ctrl+A)与**整行选择**。
  - **逐节点可变行高**(`OnMeasureItem`)。
  - **增量输入查找**(type-to-find)。
  - **逐单元格自绘**(`OnDrawNode` / `OnAfterCellPaint`)。
  - **内联单元格编辑**(F2 / 双击;Enter 提交、Esc 取消;`OnEditing` / `OnNewText`)。
  - **树内节点拖放** —— 重排或改变父子关系,带 accent 落点标记与循环重父化守卫。
- **TTySplitter** —— 拖动以调整相邻控件大小。
- **TTyStatusBar** —— 分栏状态栏。
- **TTyToolBar** —— 带分隔符的工具栏。
- **TTyDateTimePicker** —— 分段式日期/时间编辑 + 下拉日历 + 时间微调。
- **TTyCalendar** —— 支持 日 → 月 → 年 逐级钻取的日历。

### 新增 — TTyForm

- 原生窗口**缩放**(Windows 自绘边框:`WS_THICKFRAME` + `WM_NCCALCSIZE` / `WM_NCHITTEST`),
  新增 **`Resizable`** 属性;最大化铺满显示器工作区;标题栏拖动 + 顶边缩放。
- 系统**圆角 + 原生投影**(Windows 11 DWM / macOS),默认开启,可通过 CSS 关闭。

### 新增 — 交互、主题、国际化

- **助记符(Mnemonics)** —— `&` 加速键,Alt 下划线显示 + Alt+字母激活,覆盖菜单、按钮、复选框、
  单选钮、分组框、标签、标签页。
- **TTyNativeStyler** —— 让原生 / 第三方 LCL 控件与当前主题协调一致。
- **TTyComboBox** —— 共享的主题化下拉浮层。
- **国际化** —— `resourcestring` + 英文与简体中文 `.po` 词条(主题诊断、设计期字符串、演示程序),
  演示程序支持运行时切换语言。

### 修复

- **TreeView** —— 节点图标不显示(ImageList 绘制被 BGRA 合成覆盖,改为合成之后再画;真正的根因是
  在加列之前就设了 `MainColumn`);HiDPI 垂直轴(滚动 / 命中测试 / 滚动到可见);超大范围的内嵌
  滚动条(最小滑块尺寸、64 位位置映射、构造期创建);展开箭头尺寸;水平滚动;销毁时托管节点数据
  泄漏;删除 / 清空时多选计数完整性。
- **TTyForm** —— 最大化底边钻到任务栏下方;双击最大化"原地变大";顶边缩放;顶部边框过宽。
- **主题** —— 双模式主题以无模式方式加载时崩溃;`TTyNativeStyler` 在深色主题下的文字颜色。
- **TTyEdit** —— 光标高度改为跟随字体行高(原先绑定盒子高度,在树的内联编辑器等紧凑宿主里只有半高)。
- **TTyMemo** —— 文本测量性能(逐行宽度缓存)。

### 平台

- **macOS** —— 编译 + 运行修复(系统主题检测用 process 单元、`CGFloat`、多显示器启动定位)。
- 自绘编辑控件的**输入法(IME)**支持(Qt6 / GTK2)。

### 说明

- 原生窗口缩放本版本**仅 Windows**;GTK / Qt / Cocoa 回退到手动缩放边距(原生交接计划中)。

## [2.0.0] — 2026-06-20

2.x 初始基线:基于 `.tycss` v2 主题引擎(先合并后解析、分层 token、双 `@mode`、跟随系统亮/暗 + 强调色、
热重载 + lint)的全自绘控件集,12 套内置主题,逐控件 `About` 元数据,以及发布工具链。
