# TTyDBCtrlGrid

`TTyDBCtrlGrid` 把同一套控件排版用于多条数据记录。它在 `tycontrols_db` 包的 “TyControls Data Controls” 工具栏中，适合显示联系人卡片、带预览图的条目，或者每条记录需要几个编辑器的表单。

1. 把 `TTyDBCtrlGrid` 放到窗体上，设置 `DataSource`。
2. 在设计器里把 `TTyDBEdit`、`TTyDBText` 等 TyControls 放进左上角的第一块面板。给数据感知控件设置 `DataField`。它们可以直接使用网格的 `DataSource`，也可以绑定独立数据源。设计器里这些控件就是网格的子控件，可以照常移动、选中和删除；窗体文件把它们存为网格的子控件，运行时读入后放进活动面板。设计器里其余面板画有斜线：放在第一块面板以外的控件也会保存，但运行时被第一块面板的边缘裁掉。
3. 用 `RowCount`、`ColCount` 和 `PanelWidth`、`PanelHeight` 设置可见布局。宽高以 96 PPI 为单位。默认是一列三行，每块 200 × 72。

代码创建子控件时，把 `Parent` 设为网格的 `Panel`，通常仍以窗体为 `Owner`。窗体文件只保存这套模板。活动面板随当前记录移动，模板控件可以获得焦点和编辑。其余面板使用同一布局离屏绘制，点击后切换当前记录。模板里的表格正在编辑单元格时，编辑控件只出现在当前记录里，`OnCreateEditLink`、`OnSelectEditor` 提供的控件也一样。离屏绘制用的模板副本只建一次，之后只在面板里的记录变化时重新读取字段；模板控件的位置、字体、文字、样式，或网格的行列数、面板大小、PPI、主题变化时才重建。运行时改了模板里非数据控件的其他内容（图片、图像序号等）后，调用 `InvalidateReplicas` 让其余面板重建。需要处理子控件的运行时事件时，将事件绑定在模板控件上。需要给每条记录绘制自定义内容时，使用 `OnPaintPanel`。

默认 `Orientation = cgoVertical`，每行从左到右填满后进入下一行，滚动条在右侧。`cgoHorizontal` 先填满一列，再进入下一列，滚动条在下方。点击、滚轮以及网格取得焦点后的方向键和 Page Up / Page Down 都可切换记录。当前记录是新插入的或正在编辑时，数据集先取消或保存它，点击仍然转到那块面板原来显示的记录。Home 和 End 跳到首末记录。Insert 插入记录，Ctrl+Insert 在末尾追加记录，Ctrl+Delete 删除当前记录（和 VCL 一样，单按 Delete 不删除，也不弹确认），分别受 `AllowInsert`、`AllowDelete` 和数据集的可修改状态限制。网格有焦点时按 Enter 或 F2 进入第一个模板控件（编辑状态）。双向数据集支持记录面板。

焦点在模板控件里时，按键和 VCL 的 `TDBCtrlGrid` 一样处理：Tab、Shift+Tab 在模板控件间移动，越过最后（第一）个控件时转到下一条（上一条）记录，在最后一条记录之后且 `AllowInsert` 为 True 时追加新记录；Enter 和 F2 回到网格；Esc 取消当前记录的修改并回到网格。自己要用 Tab 或 Enter 的控件（如 `WantTabs`、`WantReturns` 的备注框）仍然自己处理这两个键；下拉列表打开时的 Esc 先用来关闭列表。控件通过 LCL 的 `CM_WANTSPECIALKEY` 表示自己要用某个键，第三方控件也可以这样回答。网格的 `OnKeyDown` 也会收到模板控件里的按键（Alt 组合键除外，没有绑定数据时也会收到），此时 `Sender` 是那个控件；在事件里把 `Key` 设为 0，网格和控件都不再处理这个键。`EditMode` 表示焦点是否在模板控件里，`DoKey` 可在代码里执行同样的动作。

| 外观 | 调整方式 |
|---|---|
| 整个网格 | `TyDBCtrlGrid` |
| 每条记录的面板 | `TyDBCtrlGridPanel`，支持 `:selected`、`:focus` |
| 当前记录底色 | 主题中的 `--dbctrlgrid-selected-bg`，或本控件的 `SelectedColor` |
| 面板边框 | `PanelBorder = cgbSingle` 使用主题边框，`cgbNone` 隐藏边框 |

`SelectedColor` 写入本控件的 `StyleOverride`。设为 `clDefault` 可恢复主题。示例：

```css
TyDBCtrlGridPanel {
  border-color: var(--border);
}
TyDBCtrlGridPanel:selected {
  background: var(--dbctrlgrid-selected-bg);
}
```

`OnPaintPanel` 在背景和边框之后、子控件之前调用。通过参数 `ACanvas` 和 `ARect` 绘制即可。此时字段读取的是正在画的记录，回调中应只读取字段。数据集导航、写入和改变模板控件布局可安排在普通交互事件中。

另见[数据感知控件](dbcontrols.md)和[数据表格](dbgrid.md)。
