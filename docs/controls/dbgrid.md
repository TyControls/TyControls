# 数据表格（TTyDBGrid）

## 1. 概述

`TTyDBGrid` 是 `tycontrols_db` 包里的数据表格：把 `DataSource` 指向一个 `TDataSource`，每一行就是数据集的一条记录，每一列是一个字段。行为照 LCL 的 `TDBGrid`——同样的 `Options`、同样的键盘规则、同样的事件名——外观和交互（主题、勾选框、下拉、掩码、日期编辑器、列宽拖动、列拖动）沿用本库的 `TTyStringGrid`。

| 项目 | 值 |
|---|---|
| 单元 | `tyControls.DB.Grid`（`TTyCustomDBGrid` 放全部实现，`TTyDBGrid` 只发布） |
| 建在 | `TTyCustomStringGrid` |
| LCL 对应 | `TDBGrid`（`DBGrids` 单元） |
| 组件面板 | `TyControls Data Controls` 页 |
| typeKey | `TyDBGrid`，父键 `TyGrid` |

完整的演示见 [examples/classic/dbgrid](../../examples/classic/dbgrid/)：一千条订单的内存表，设计期定义的列（勾选框、查找下拉、备注、带格式的金额），导航条，标题点击排序，多选删除，只读开关。

数据感知控件共同的东西（包、安装、界面语言、`DataSource` 的规则）见 [dbcontrols.md](dbcontrols.md)。

---

## 2. 表格里只有一屏记录

表格从不把数据集复制一份。它和 LCL 的 `TDBGrid` 一样只看一个「窗口」：数据连接的 `BufferCount` 是正文放得下的整行数，`RowCount` 是窗口里的记录数，第 i 行就是窗口里第 i 条记录。数据集有一百万行，表格也只读屏幕上那几十行；窗口的大小随控件高度、行高、标题行和主题变化。

所以：

- **当前行跟着数据集走。** `Row` 永远是数据集的当前记录；方向键、翻页、点击别的行、代码里 `Row := 5`，都变成数据连接的 `MoveBy`，表格只在数据集滚动之后跟上。
- **整行滚动**，没有像素级的平滑滚动（和 LCL 一样）。
- **单元格文本来自字段**：`Field.DisplayText`；`NULL` 就是空。`Cells[]` 那一套存储表格不用，往里写什么都不会显示出来。

---

## 3. 选项

`Options` 的类型就是 LCL 的 `TDBGridOptions`，`OptionsExtra` 是 `TDBGridExtraOptions`，默认值也和 LCL 相同。给 `TDBGrid` 写的窗体，`Options = [...]` 那一行原样读得进来，含义相同。底层字符串表格自己的 `Options` 在这里不发布。

| LCL 选项 | 在这里 |
|---|---|
| `dgTitles`、`dgIndicator`、`dgRowLines`、`dgColLines` | 标题行、指示列、横线、竖线 |
| `dgColumnResize`、`dgColumnMove` | 拖分隔线改列宽、拖标题换列的位置 |
| `dgEditing`、`dgRowSelect`、`dgAlwaysShowSelection` | 可编辑、整行选择（同时去掉编辑，照 LCL）、失焦时选区不变淡。整行选择时当前记录整行是一个选中色，当前格不单独显示（照 LCL / VCL） |
| `dgTabs` | Tab 在格之间走，见第 5 节 |
| `dgConfirmDelete`、`dgCancelOnExit`、`dgDisableDelete`、`dgDisableInsert` | 见第 6 节 |
| `dgMultiselect`、`dgPersistentMultiSelect` | 见第 8 节 |
| `dgHeaderHotTracking`、`dgHeaderPushedLook`、`dgCellHints`、`dgTruncCellHints`、`dgCellEllipsis`、`dgRowHighlight`、`dgThumbTracking`、`dgDblClickAutoSize` | 对应底层表格的同名能力 |
| `dgDisplayMemoText` | 备注字段显示内容（否则显示 `(MEMO)`），并且可以就地编辑 |
| `dgAlwaysShowEditor` | 编辑器常开：表格拿着焦点时，当前格一直开着编辑器，跟着当前记录和列走。只是开着编辑器不会让记录进入编辑，第一次改动才 `Edit`（和 LCL 一样）；数据源不 `AutoEdit` 时不开。`dgRowSelect` 下自动去掉（照 LCL）。`Esc` 先丢掉刚敲的内容；编辑器打开以后一直没改动过时（敲了又删回原样也算改动过）按 `Esc`，取消整条记录的修改（和不开这一项时编辑器关掉后再按 `Esc` 一样，也和 VCL 一样），所以改动过就要按两次。字段带 `EditMask` 时，只是经过、值和打开时一样的记录照样能离开。其余规矩同底层表格的 `goAlwaysShowEditor`，见 [grid.md](grid.md) |
| `dgAutoSizeColumns` | 数据集每打开一次，各可见列按标题和窗口里的记录适宽一次（照 LCL）；之后用户拖过的列保持用户的宽度，到下一次打开再适宽。适出来的宽度算作列的默认宽度，不写进 `.lfm`，保存记录、刷新也不会把它改回字段的宽度。关掉这一项，列回到字段 `DisplayWidth` 给的宽度。设计器里不适宽（那里的宽度是要写进窗体的）。见第 4 节 |
| `dgAnyButtonCanSelect` | 照收、读回，**没有效果** |
| `dgeAutoColumns`、`dgeCheckboxColumn` | 没有设计期列时按字段自动建列；布尔字段画成勾选框 |

---

## 4. 列

`Columns` 是一个 `TTyDBGridColumns`，项是 `TTyDBGridColumn`：继承了本库表格列的全部属性（`EditorKind`、`PickList`、`ReadOnly`、`ValueChecked` 等），另加 `FieldName`、`DisplayFormat` 和只读的 `Field`。只有排序和分组用的几个（`SortKind`、`GroupIndex`、`GroupDirection`、`Groupable`、`GroupInterval`）在这里不起作用，对象查看器不列出，见第 9 节。

- **自动列**：没有设计期列、`dgeAutoColumns` 开着时，数据集打开就按字段各建一列——字段的可见性、`DisplayName` 作标题、按 `DisplayWidth` 换算的宽度、对齐、只读。自动列不写进 `.lfm`，设计器里也不建；加一个设计期列，自动列就全部撤掉（LCL 同样如此）。
- **设计期列**：只显示列出的字段。标题、宽度、对齐在用户没设之前跟着字段走（字段的 `DisplayLabel` 改了，标题跟着改）；设过的才写进 `.lfm`。
- **`DisplayFormat`**：只有列自己设了，才推给数值或日期字段（照 LCL 的 `TColumn`）；没设时读出来是字段自己的。
- **勾选框**：布尔字段在 `dgeCheckboxColumn` 下画成勾选框，NULL 是灰态；列的 `CellDisplay` 不是 `gcdText` 时（比如用 `gcdImage` 显示图标）只按它画，不画勾选框，点中间照样切换，列的 `EditorKind` 设成 `gekCheckBox` 也一样；明确设成 `gcdText` 和没设一样，还是勾选框，要显示文字就去掉 `dgeCheckboxColumn`。别的字段把列的 `EditorKind` 设成 `gekCheckBox`，按 `ValueChecked` / `ValueUnchecked` 读写。
- **查找字段**（`fkLookup`）编辑时是下拉，列表来自 `LookupDataSet`，选中后写回键字段。
- **省略号列**（`EditorKind = gekEllipsis`）：「…」按钮只画在当前格里（照 LCL / VCL 的 DBGrid），别的行整格显示值；有按钮的那一格，文字给按钮让位。
- **按钮列**（`CellDisplay = gcdButton`）：每格画成按钮，标题是字段的文字。点击触发 `OnCellButtonClick(Sender, ACol, ARow)`，这时数据集已经在那条记录上，直接读字段就行。正在编辑的记录存不进去、转不到那一条时，不触发。双击或按 F2 仍会打开编辑器，不想要就把列设成 `ReadOnly`。
- **图片**：`Images` 设图像列表（`TTyVirtualImageList` 或 LCL 的 `TImageList`）。`CellDisplay = gcdImage` 的列，字段的值是图片在列表里的序号；列的 `ImageName` 或 `ImageIndex` 是标题上的图标。
- **评分**（`CellDisplay = gcdRating`、`EditorKind = gekRating`）：点第几颗星就写几分，写进去之后触发 `OnRatingChange`。
- **列的文字**：`TextColor`、`FontStyle`（这一列的格子）和 `TitleTextColor`、`TitleFontStyle`（这一列的标题），对应 VCL / LCL 的 `TColumn.Font`、`Title.Font` 的颜色和样式，在对象查看器里设。规矩同字符串表格，见 [grid.md](grid.md)。
- **当前列**：`SelectedIndex`（当前列在 `Columns` 里的下标）、`SelectedColumn`（当前列）、`SelectedField`（当前列的字段；写入时光标跳到显示这个字段的第一列）。指示列在这里不是一列，所以当前列就是 `Col`：`SelectedIndex = Col`，没有列时是 -1。LCL 的 `Col` 把指示列也算作第 0 列，`SelectedIndex` 是 `Col` 减去它；移植时直接用 `Col` 或 `SelectedIndex` 都行，不用再减。
- **`ColCount`**：只读，就是 `Columns.Count`。数据表格的列对应字段，增删列请改 `Columns`（字符串表格的 `ColCount` 可写）。
- **`ShowFocusCell`**：当前格用不用自己的底色（`TyGridActiveCell`）和焦点框，默认开，同字符串表格；整行选择时不起作用（整行一个颜色）。
- **备注**显示 `(MEMO)`，开了 `dgDisplayMemoText` 显示内容；**其他 blob** 显示 `(blob)`，不能编辑。
- **按内容适宽**：`AutoFitColumn(列)` 把一列调到刚好放下标题和窗口里的记录（按显示出来的文字量），`AutoSizeColumns` 对所有可见列做同样的事；双击列分隔线（`dgDblClickAutoSize`）走的也是这条路。勾选框列只量标题。量的是窗口里的那一屏记录，不会去扫整个数据集。以前这几条只量了标题。
- **对象字段**：Delphi 的 ADT、数组字段可以展开成子列（`ExpandColumns`、列的 `Expanded`）。FPC 的 `db` 单元没有这类字段（没有 `TObjectField` / `TADTField` / `TArrayField`，`ftADT`、`ftArray` 建不出字段对象，`TField` 也没有子字段），Lazarus 的数据集产生不了它们，所以这里没有展开子列的功能。

---

## 5. 移动与滚动

| 操作 | 结果 |
|---|---|
| ↑ / ↓ | 上一条 / 下一条记录。↓ 越过最后一条时，在可以修改、没有 `dgDisableInsert` 时追加一条 |
| PgUp / PgDn | `MoveBy(±窗口行数)`，和 LCL 一样不留重叠行 |
| Ctrl+Home / Ctrl+End | 第一条 / 最后一条记录 |
| Home / End | 第一列 / 最后一列 |
| 滚轮 | 每格一条记录 |
| Tab / Shift+Tab | 在格之间走；过了窗口最后一行的最后一格，接着走到下一条记录的第一格（到底时追加，规则同 ↓）；Shift+Tab 反过来 |
| Enter | 提交这一格并走到下一条记录（本库表格的习惯） |
| 点击别的行 | `MoveBy(行差)` |

纵向滚动条是表格自己按记录算的：数据集能按 `RecNo` 定位（`IsSequenced` 且没有过滤）时，范围是全部记录，位置是 `RecNo - 1`，拖滑块就是设 `RecNo`；还没保存的新记录没有编号，滑块停在它下面那条的位置（追加的停在末尾），这时点箭头、翻页与按方向键、PgUp / PgDn 一样；否则用 LCL 的三段式（开头、中间、结尾），点一下走一条，翻页或拖到两端走一个窗口。横向滚动是底层表格自己的。

---

## 6. 编辑、插入、删除

- 在当前记录上打开编辑器——直接打字、F2、双击——数据集就进入编辑（`DataLink.Edit`）；数据集不肯（比如数据源的 `AutoEdit` 关着），这一格就当只读，按键被吞掉。
- 编辑器的初值是 `Field.Text`（`dgDisplayMemoText` 下备注是内容），掩码是字段的 `EditMask`，`OnFieldEditMask` 可以改。字符串字段最多输入字段的 `Size` 个字符。
- 掩码没填满的值不会写进字段：Enter、方向键、点别的格都会停在原地并给出掩码的提示，只能补全或按 Esc 放弃。数据集 `Post`（导航条的「保存」或代码里调用）也一样会被拦下，抛出掩码的错误，记录保持编辑状态，不会把其他字段先存进去。
- 离开这一格时写进字段（`Field.Text`），离开这条记录时由数据集自己 `Post`；导航条上点保存时，开着的编辑器里的文字也会先写进去。
- 编辑器里的文字只写进打开编辑器时的那条记录。代码在 `DisableControls` 和 `EnableControls` 之间移动数据集时，表格得不到通知，就用书签核对当前记录：不是那一条，或者没法核对（没有书签的数据集），文字就不写。还没保存的新记录没有自己的书签，只要看不出它换过就照写：记录没有变少，插入的位置没变，原来有的内容还在。记录变多不算换过，因为共享的表别人会添加记录，查询会分批读取；但这时原来有内容的字段都不能变空（换了内容不要紧，保存按钮可能先写了自己的字段），所在的行也不能变。有内容的新记录（包括 `OnNewRecord` 填的编号）存进去以后又重新编辑的，内容没变也认得。所以保存按钮里先 `DisableControls` 再 `EndEdit(True)`、`Post` 也不会丢掉正在输入的文字。看不出来的情况是：代码在原处又插入一条新记录，内容和原来的一样，或者已经往里填了值（还没填过内容的新记录，再 `Append` 或 `Insert` 一次就会被数据集自己取消）；新记录存进去以后代码又添加了一条，内容和原来的一样，或者已经往里填了值，原来有内容的字段都不空。要稳妥，先 `EndEdit(True)`，再 `DisableControls`。
- 粘贴、剪切和点勾选框不经过编辑器，也只写进表格当前行显示的那条记录：控件被禁用、数据集已经移到别的记录上时，什么也不写，那条记录也不会进入编辑。
- Esc：编辑器里按，撤销这一格；没有编辑器时按，取消整条记录。
- Insert 键插入；Ctrl+Del 删除，`dgConfirmDelete` 时先问（主题化的消息框，经 protected virtual `ConfirmDeleteRecord`，子类可以换掉）。
- 一条插入之后谁也没动过的新记录，上移、下移、点别的行、焦点离开（`dgCancelOnExit`）时自动取消。用户改了一格，值正在写进去的时候，事件处理程序（比如 `OnCellEdited`、字段的 `OnValidate`）把焦点移到别的控件上，不算用户离开：值照样写进新记录，记录留着。
- 离开新记录或正在编辑的记录时，数据集先取消或保存它，各行可能因此错开。点哪一行，仍然转到那一行原来显示的记录；`Row := n`、Enter、上移、下移、滚轮也按原来看到的行算。到达后触发一次 `AfterScroll`，数据集自己取消新记录时是不触发的。目标不在看得见的行里时只能按行数推算：`TMemDataset`、`TDbf` 把新记录存到末尾，排序的表存到别的位置，`TDbf` 取消插入后回到第一条，这时会从那里算起。
- 字段或数据集拒收（`OnValidate`、`BeforePost` 抛异常）时，异常照常交给应用程序，编辑器留在原格，里面是用户刚才输入的内容。
- 不能编辑的情况：表格 `ReadOnly`、没有 `dgEditing`、数据连接只读、数据集或字段不能修改、列 `ReadOnly`、计算字段、自增字段、键字段不能改的查找字段、没开 `dgDisplayMemoText` 的备注。勾选框在这些情况下点了也不翻转，也不触发 `OnCheckBoxChange`。

---

## 7. 指示列

`ShowRowNumbers` 默认关闭。打开后，`dgIndicator` 指示列会自动加宽，在状态标记旁显示从 1 开始的记录序号；关闭后恢复打开前的宽度。宽度按记录总数的位数、字体和 PPI 量出，三者有变化（包括分批读取的数据集在滚动中读进更多记录）才重新量，绘制时不量。序号随数据集排序变化，滚动时连续编号。绘制行号不会切换当前记录。数据集已过滤、不支持顺序定位、正在插入记录或未提供有效的 `RecNo` 时，行号留空。关闭 `dgIndicator` 会同时隐藏状态标记和行号。

行号沿用 `TyGridIndicator` 和 `TyGridIndicatorActive` 的文字样式。可在 [DBGrid 示例](../../examples/classic/dbgrid/) 中点击列标题排序，比较行号和订单 ID。

指示列（`dgIndicator`）在当前记录那一行画状态：

| 状态 | 标记 | 主题令牌 |
|---|---|---|
| 浏览 | 指向记录的三角 | `--glyph-dbgrid-browse` |
| 编辑（`dsEdit`） | I 形竖线 | `--glyph-dbgrid-edit` |
| 插入（`dsInsert`） | I 形竖线，用插入色 | `--glyph-dbgrid-insert` |
| 多选中的其他行 | 圆点 | `--glyph-dbgrid-selected` |

主题给了令牌就用那个图标字体字形，没给就由表格自己画。颜色取指示列（`TyGridIndicator`）的文字色；插入色取主题给选中单元格的底色（`TyGridCell:selected`，通常是主题的强调色）。从右往左的布局里指示列在右边，三角指向左边。

---

## 8. 多选

打开 `dgMultiselect` 后（规则照 LCL）：

- 普通点击：只选中点到的那条；
- Ctrl+点击、Ctrl+小键盘 `*`：切换这一条的选中状态；
- Shift+↑ / Shift+↓：把选区延伸到移到的那一条；往回走则收缩；
- 其他移动（不按 Shift 的方向键、翻页、Ctrl+Home / End）：只选中移到的那条；
- `dgPersistentMultiSelect`：上面这些都不清空选区，只有 Ctrl+点击改它。

选中的行画成选中单元格的样子，指示列里有一个圆点。数据集关闭、换了数据源、去掉 `dgMultiselect` 时选区清空。

`SelectedRows`（`TTyBookmarkList`，对应 LCL 的 `TBookmarkList`）：

| 成员 | 说明 |
|---|---|
| `Count`、`Items[i]` | 选中的记录数、第 i 条的书签 |
| `CurrentRowSelected` | 当前记录选中没有；赋值就选中或取消 |
| `IndexOf(书签)` | 这条记录在不在里面（-1 = 不在） |
| `Clear` | 清空选区 |
| `Delete` | 把选中的记录从数据集里删掉，然后清空 |
| `Refresh` | 去掉记录已经不在的书签，有去掉的返回 True |

书签由数据集生成和释放。删除选中的记录：

```pascal
if Grid.SelectedRows.Count > 0 then
  Grid.SelectedRows.Delete;
```

逐条处理：

```pascal
for i := 0 to Grid.SelectedRows.Count - 1 do
begin
  Orders.GotoBookmark(Grid.SelectedRows[i]);
  Total := Total + Orders.FieldByName('Amount').AsFloat;
end;
```

`TBufDataset` 和 `TSQLQuery` 的书签是指向记录的指针。选中的新记录被 `CancelUpdates` 取消后，表格会把它们从选区里去掉。删除并 `ApplyUpdates` 之后，那一项变成 `nil`，后面各项的序号不变，所以可以在循环里逐条删除、逐条提交；`Refresh` 会去掉这些空项。`DisableControls` 期间表格收不到通知，这时取消或提交更改之后要马上调用 `Refresh`，再使用 `Items` 或者新增记录。

`TMemDataset` 的书签是记录在表里的位置。别的代码删掉一条记录后，它后面的书签都会错到下一条上，原来选中的那些记录就不再是选中的。删除选中的记录要用 `SelectedRows.Delete`，它从表里靠后的记录删起；自己写循环逐条删除会删错。

`TDbf` 和 `TJSONDataSet` 说不出书签还有没有对应的记录。这时 `Refresh` 会逐条定位过去看，再回到原来的记录，不触发数据集的滚动事件；正在编辑记录时不检查，选区不变。

书签可能换到别的记录上，所以表格还记着每条选中记录的内容（blob 除外）。画出选中的行、`CurrentRowSelected` 和 `Delete` 都会核对，内容对不上的记录不算选中，也不会被删；内容完全相同的两条记录分不出来。用户改了选中的记录，它仍然是选中的。程序在 `DisableControls` 期间改了它，标记可能失效，改完后再设一次 `CurrentRowSelected := True`。`TSQLQuery` 设了 `RefreshSQL`，`ApplyUpdates` 时服务器又改了别的字段，标记也会失效。被筛选隐藏的记录，`Delete` 不删。

`Count`、`Items` 和自己写的循环不核对内容，所以程序重新加载数据时要调用 `Clear`。

---

## 9. 排序与筛选

本库表格自带的客户端排序、筛选和分组，在数据表格里是关掉的：它们按表格自己的存储工作，而这里屏幕上只有一个窗口，把窗口里的几十行排一下序没有意义。标题上也没有筛选按钮。

排序交给数据集。点标题触发 `OnTitleClick(Column)`，在里面让数据集排序：

```pascal
procedure TMainForm.GridTitleClick(Column: TTyDBGridColumn);
begin
  if (Column.Field <> nil) and (Column.Field.FieldKind = fkData)
    and not Column.Field.IsBlob then
    Orders.IndexFieldNames := Column.FieldName;   // TBufDataset；SQL 查询就改 ORDER BY
end;
```

筛选同理，用数据集的 `Filter` / `Filtered`，或者改查询语句。

---

## 10. 事件

事件名和 LCL 一样；凡是 LCL 传 `TColumn` 的地方，这里传 `TTyDBGridColumn`。单元格的事件在执行期间，数据连接的当前记录就是那一格所在的行，所以 `Column.Field.AsString` 读到的是那一行的值，数据集的当前记录不会因此移动。

| 事件 | 什么时候 | 和 LCL 的差别 |
|---|---|---|
| `OnCellClick(Column)` | 在正文格上点左键，记录已经移过去之后 | LCL 在松开时触发，这里在按下时 |
| `OnTitleClick(Column)` | 在标题上按下、在同一个标题上松开、中间没拖走 | 拖分隔线或拖列不算 |
| `OnColExit` / `OnColEnter` | 当前列要变时（还在旧列上）/ 变了之后 | — |
| `OnColumnMoved(Sender, FromIndex, ToIndex)` | 用户拖标题把一列换了位置之后 | 两个数是显示位置（列的 `Position`） |
| `OnColumnSized` | 用户松开列分隔线时 | — |
| `OnDrawColumnCell` | 画一格时，底色已铺好、文字还没画 | 多两个参数：画家 `APainter`、`var AHandled`（置 True 表格就不画自己的文字）；表格是用画家画的，没有 `Canvas` 可画。`Rect` 是整个格子，不管它露出多少；调用期间绘制被裁到格子露出来的部分，所以按 `Rect` 排版就行，不用自己处理被边缘或固定列遮住的那一段 |
| `OnDrawColumnTitle` | 画完一个标题之后 | 多一个画家参数 |
| `OnPrepareCanvas` | 画一格之前 | **签名不同**：最后一个参数是 `var AStyle: TTyGridCellAppearance`（底色、文字色、字体、对齐），改它就改这一格的样子；LCL 是让你改 `Canvas` 的画笔和字体。标题不经过它，标题用 `OnGetHeaderStyle` |
| `OnFieldEditMask` | 编辑器要掩码时 | — |
| `OnGetCellHint(Sender, Column, var AText)` | 鼠标移到一格上（要开 `dgCellHints`） | — |
| `OnSelectEditor(Sender, Column, var Editor)` | 编辑器要打开时 | `Editor` 进来是 nil（表的编辑器是内部的，换不出来）；放一个自己的控件进去，它就盖在这一格上当编辑器：拿到字段文字，离开这一格时读回来。按键归那个控件自己管 |
| `OnUserCheckboxState(Sender, Column, var AState)` | 勾选框要画（或要读）它的状态时 | — |
| `OnEditButtonClick` | 点了 `gekEllipsis` 列的「…」按钮 | — |

`OnDrawColumnCell`、`OnDrawColumnTitle` 交出来的画家在 macOS 的 Retina 屏上按屏幕的实际像素画：直接动 `APainter.Bitmap` 时坐标要换成图层像素，见[在 Retina 屏上直接画图层](../events.md#在-retina-屏上直接画图层)。

底层表格已有、对数据表格也有用的事件照样发布：`OnGetCellStyle`、`OnGetCellBorder`、`OnGetHeaderStyle`、`OnColumnSizing`、`OnEndColumnSize`、`OnColumnMove`、`OnClickCell`、`OnDblClickCell`、`OnRightClickCell`、`OnHeaderClick`、`OnHeaderRightClick`、`OnTopLeftChanged`、`OnCellButtonClick`、`OnCanToggleCheck`、`OnCheckBoxChange`、`OnRatingChange`、`OnColumnCalc`、`OnGetFooterText`，以及鼠标、键盘、滚轮事件。其中 `OnCanToggleCheck` 可以拒绝一次勾选，`OnCheckBoxChange` 和 `OnRatingChange` 在值写进字段之后触发（记录还没有保存）。

---

## 11. 表尾汇总

`ShowFooter := True` 打开底部的汇总带，`FooterHeight` 是它的高度。窗口的行数、翻页和滚动条都会给它让出位置。

底层表格的表尾汇总（列的 `Aggregate`）在数据表格里不自动遍历数据集——数据集可能有一百万行，每画一次都遍历一遍不现实；只汇总屏幕上的几十行又是错的数。所以没有接 `OnColumnCalc` 时表尾是空的，设了 `Aggregate` 也一样。表尾的值由 `OnColumnCalc` 给出，在数据变了的时候自己算一次：

```pascal
procedure TMainForm.RecalcTotal;
var
  bm: TBookmark;
begin
  FTotal := 0;
  bm := Orders.GetBookmark;
  Orders.DisableControls;
  try
    Orders.First;
    while not Orders.EOF do
    begin
      FTotal := FTotal + Orders.FieldByName('Amount').AsFloat;
      Orders.Next;
    end;
    Orders.GotoBookmark(bm);
  finally
    Orders.FreeBookmark(bm);
    Orders.EnableControls;
  end;
  Grid.Invalidate;
end;

{ Orders.AfterOpen、AfterPost、AfterDelete 都接到这里 }
procedure TMainForm.OrdersChanged(DataSet: TDataSet);
begin
  RecalcTotal;
end;

procedure TMainForm.GridColumnCalc(Sender: TObject; ACol: Integer; var AValue: Double;
  var AHandled: Boolean);
begin
  if Grid.Columns[ACol].FieldName = 'Amount' then
  begin
    AValue := FTotal;
    AHandled := True;
  end;
end;
```

值写成 `0.##`；列的 `AggregateFormat` 可以换一种写法，比如 `'"合计 "#,##0.00'`。没有 `AggregateFormat` 时，列的 `Aggregate` 决定值前面的字（`gagSum` 是「合计」）。`OnGetFooterText(Sender, ACol, var AText)` 可以改写任何一列的文字，没有值的列也问，记录数之类的文字写在这里就行。

SQL 数据库上更好的做法是 `SELECT SUM(Amount)` 单独查一次。

---

## 12. 主题

`TyDBGrid` 的父键是 `TyGrid`：主题里没写 `TyDBGrid` 规则时，数据表格和 `TTyStringGrid` 长得一模一样，17 个内置主题都没有写它。表格的各个部分用的是表格自己的键（`TyGridCell`、`TyGridHeader`、`TyGridIndicator`、`TyGridCheckBox` 等），和字符串表格相同。想只给数据表格换个样子，选择器写 `TyDBGrid`：

```css
TyDBGrid { border-color: var(--accent); }
```

指示列的四个图标令牌见第 7 节。

---

## 13. 和 LCL 的 TDBGrid 不一样的地方

- **选项**：`dgAnyButtonCanSelect` 读得进来但不起作用。
- **适宽**（`dgAutoSizeColumns`）：设计器里不适宽；适出来的宽度不写进 `.lfm`。留白按本库表格的单元格内边距算（LCL 是固定加 15 像素）。
- **编辑器常开**（`dgAlwaysShowEditor`）：在开着的编辑器里改了内容、再由代码 `Post`（比如快捷键）时，保存之后编辑器回到当前格；LCL 要等用户再动一下才重新打开。
- **滚动条显隐**：能按 `RecNo` 定位的数据集，记录放不下窗口时才显示；其他数据集窗口满了就显示（LCL 只要多于一条就显示）。`Filtered` 的数据集一律按三段式处理（LCL 只在拖动时这样算）。三段式下把滑块拖到两端也只走一个窗口，不直接跳到第一条 / 最后一条。
- **滚轮**按格数走（一次滚两格走两条）；LCL 每条消息走一条。
- **Enter** 提交并走到下一条记录（本库表格的习惯）；LCL 是打开编辑器。
- **Tab** 在窗口最后一格总会走到下一条记录（必要时追加）；LCL 在记录正在编辑或表格不能修改时把焦点交出表格。
- **何时进入编辑**：打开编辑器就进入 `dsEdit`；LCL 是第一次改值时。没改就离开的记录由数据集自己撤销，结果一样。
- **多行粘贴**只落在当前记录那一行。
- **排序与筛选**交给数据集（第 9 节）；**表尾汇总**交给 `OnColumnCalc`（第 11 节）。
- **事件**：列参数是 `TTyDBGridColumn`；画图的事件带画家参数，`OnPrepareCanvas` 改样式而不是画布，`OnSelectEditor` 的 `Editor` 进来是 nil，`OnCellClick` 在按下时触发，`OnColumnMoved` 报的是显示位置（第 10 节）。
- **多选**时当前行不画「三角加圆点」，只画它的状态；它选没选中看行的底色。
- 对象查看器里 `FieldName` 是普通文本框，没有字段名下拉。
