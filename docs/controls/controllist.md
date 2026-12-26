# TTyControlList 和 TTyControlListButton

单元 `tyControls.ControlList`。从 4.0 起可用，对应 Delphi 的 `TControlList` 和 `TControlListButton`。

列表复用一份条目模板。窗体只保存模板中的控件，数据由应用持有。滚动时只绘制可见条目，不必为每条记录创建控件。

## 设计一个条目

在列表左上角的模板区放一个 `TTyLabel` 和一个 `TTyControlListButton`。可以放入 `TGraphicControl` 的后代，如图片、标签、形状和进度条。有独立窗口的编辑框和普通按钮无法在多个条目之间共享。代码创建的控件用 `List.AddControlToItem(Label1, True)` 放入模板。运行时模板的父控件可通过 `List.ItemControls` 取得。

模板里的控件用 `Align` 和 `Anchors` 跟随条目的大小，和放在面板上一样。例如 `Anchors = [akTop, akRight]` 的标签到条目右边缘的距离始终和设计时相同，列表变宽或出现滚动条时也不变；窗体按别的缩放比例显示时，这段距离跟着一起缩放。

把 `ItemCount` 设成记录数。给 `OnBeforeDrawItem` 绑定以下方法，按下标读取数据。所有行共用同一个标签，每次绘制都要为它赋值，包括空值。

```pascal
procedure TMainForm.ListBeforeDrawItem(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  Label1.Caption := Names[Index];
end;
```

在 `OnBeforeDrawItem` 里也可以只在某些行隐藏、显示或移动控件，每一行都按自己的状态排布，点击、悬停和提示也以指针所在的那一行为准。把某一行里带 `Align` 的控件设成 `Visible := False`，这一行的其他控件会补上它的位置，和面板上一样；想让其他控件留在原位，就改用 `OnShowControl` 来隐藏。

画完一行后，控件回到条目平时的位置，一行的排布不会影响下一行：某一行的标签因为文字多而变高，其他行不变；同一侧对齐的几个控件，次序也始终不变。平时隐藏、只在某些行显示的控件也有自己的位置和次序，一样跟随条目的大小和缩放。`Visible`、`Caption`、字体和代码自己设的位置、大小不会被还原，设过一次就一直有效，所以每一行都要把会变的属性设一遍。

`Align`、`Anchors`（包括 `AnchorSide`）、`Constraints` 和 `AutoSize` 例外：在某一行里改了其中任何一个，不管写在 `OnBeforeDrawItem` 还是 `OnShowControl` 里，都只对这一行有效。画完这一行，这个控件整个恢复到画之前的样子，同一行里给它设的位置和大小也一起还原，其他行不用再把它改回来。要让所有行都这样，就在绘制之外设置一次。

用 `ItemControlAtPos` 或 `IsControlVisible` 询问还没画过的行时，如果各行的排布不同，列表会先为那一行调用 `OnBeforeDrawItem` 和 `OnAfterDrawItem`，再回答。

`ARect` 使用条目内的设备像素坐标，左上角为 `(0, 0)`。`OnAfterDrawItem` 可在条目上叠加绘制。`OnBeforeDrawItems` 和 `OnAfterDrawItems` 包围整批条目的绘制。数据变化时调用 `UpdateItem(Index)` 让一行失效，或用 `Invalidate` 让全部缓存失效。默认开启 `RowCache`，命中缓存时不会再触发该行的绘制事件。

## 布局和选择

| 属性或方法 | 用法 |
|---|---|
| `ItemHeight`、`ItemWidth`、`ItemMargins` | 逻辑像素。默认高 70，宽 0 表示占满可用宽度。多列时指定正宽度 |
| `ColumnLayout` | `cltSingle` 单列，`cltMultiTopToBottom` 纵向滚动，`cltMultiLeftToRight` 横向滚动 |
| `ItemIndex`、`HotItemIndex` | 当前条目和指针下的条目，下标从 0 开始，空值为 −1 |
| `MultiSelect` | 开启后用 Ctrl 切换、Shift 连选，用 `Selected[Index]`、`SelectedCount`、`SelectAll` 和 `ClearSelection` 操作选择 |
| `ItemRect`、`ItemAtPos`、`ItemControlAtPos` | 在客户区设备像素坐标和条目、模板控件之间换算 |
| `MakeItemVisible(Index)` | 滚动到指定条目。也可以用滚轮、方向键、Home、End、Page Up 和 Page Down |

`OnChange` 通知当前下标变化。`OnItemClick`、`OnItemDblClick` 处理条目操作。在 `OnItemClick` 里弹出模态窗口时，这次按下随之结束，行里的按钮不会停在按下的样子，也不会被点击。`OnEnableItem` 逐行控制可用性，`MarkDisabledItem` 控制禁用行的淡化效果。`OnGetItemHint` 按条目提供提示。

## 条目内的按钮

在按钮的 `OnClick` 里读 `List.ItemIndex`。只有在同一行的同一控件上按下和松开才会触发点击。要按行隐藏或禁用某个控件，请使用 `OnShowControl` 和 `OnEnableControl`，传入的 `AIndex` 是对应行的下标。在事件里可以用 `IsControlVisible(AIndex, AControl)`、`IsControlEnabled(AIndex, AControl)` 取这个控件不经过事件的默认答案。

`TTyControlListButton` 支持普通、工具和链接三种 `Style`。通过 `Images` 和 `ImageIndex` 或 `ImageName` 选择图像，用 `Layout` 和 `Spacing` 调整图文。

## TyCSS

条目里的控件和放在面板上一样跟随主题：自己没有设 `Controller` 时，用列表的 `Controller`；列表也没有设，就用列表所在容器的。之后换控制器或换主题，各行会一起重画。

`TyControlList`、`TyControlListItem` 和 `TyControlListButton` 分别继承 `TyListBox`、`TyListItem` 和 `TyButton` 的主题样式。行状态有 `:hover`、`:active`、`:focus` 和 `:disabled`。

`ItemColor` 对应 `--controllist-item-color`。`ItemSelectionOptions` 的悬停、选中、焦点属性对应 `--controllist-hot-*`、`--controllist-selected-*`、`--controllist-focused-*`，后缀为 `color`（底色）、`ink`（文字色）和 `alpha`（底色不透明度，0 到 255）。颜色取 `clDefault` 时沿用主题。默认 `UseFontColorForLabels=True`，选中的标签跟随条目文字色。这个颜色只在绘制该行时临时借给标签，不改动标签的任何属性：标签的 `ParentFont` 保持原样，列表或窗体的字体照常传到标签，保存窗体也不会多写字体。单个列表可在 `StyleOverride` 中输入裸声明，如 `--controllist-selected-alpha: 180;`。
