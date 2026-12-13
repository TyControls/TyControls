# TTyRichEdit — 富文本编辑

[English](richedit.en.md)

## 1. 它是什么，不是什么

`TTyRichEdit` 是一个自己绘制的富文本编辑器，也能只用来看。它读写 RTF 和纯文本，带格式的文字、段落、列表、表格、图片都能编辑，跟着主题和皮肤走(默认是白纸黑字的"文档外观"，也可以随主题，见 §6.1;对每个富文本都一样，编辑器也是)。它不用任何平台自带的富文本控件，所以在 Windows、macOS、Linux(GTK2、GTK3、Qt5、Qt6)上画出来和用起来都一样。

它不做的事：

- **连续编辑。** 编辑区没有分页视图和页眉页脚。主包中的 `tyControls.Print.RichEdit.Preview` 单元提供打印预览。文字可以按窗口宽度折行、按文档的纸张宽度和页边距折行(`WrapMode = rwmPage`，像写字板的"按标尺换行")，或者不折行。
- **拼写检查由应用提供词典。** 控件通过 `OnSpellCheck` 询问并绘制波浪线（§2.1）。
- **域是只读的。** 链接、目录、页码、交叉引用这些域，读出来的是文件里存的结果，显示成普通的文字和段落；控件不重新计算它们，结果里的文字也不能改(要删就选中整个域)。改了会被拒绝，原因通过 `OnEditRefused` 告诉。
- **从右往左的文字不排版。** 段落的从右往左标记会读进来、原样写回去，但段落还是从左往右排。
- 文件里控件不认识的东西(批注、脚注、修订、公式、形状、嵌入对象……)不会丢：它们作为看不见的内容或一个对象保留下来，保存时原样写回。

单元 `tyControls.RichEdit`；组件面板 `TyControls Edits` 页上是 `TTyRichEdit` 和它的标尺 `TTyRichEditRuler`。主题的类型键是 `TyRichEdit`(没写的规则从 `TyMemo` 继承)。

```pascal
uses tyControls.RichEdit, tyControls.RichEdit.Ruler, tyControls.RichEdit.Actions;
```

最小的用法：

```pascal
RichEdit1.LoadFromFile('说明.rtf');      // RTF 还是文本，看文件本身
RichEdit1.SelStart := 0;
RichEdit1.SelLength := 5;
RichEdit1.SelAttributes.Bold := True;   // 一步撤销
RichEdit1.SaveToFile('说明.rtf');
```

**TyWordpad** 就是 RichEdit 示例，工程位于 `examples/classic/richedit/TyWordpad.lpi`，编译方式与其他示例相同。将文档拖到窗口上，或运行 `TyWordpad.exe file.rtf` 打开文件。拖入图片会插入正文。菜单、工具栏和右键菜单使用 §4 的动作。「文件 → 示例文档」包含表格、图文、Word 目录、Markdown、HTML 和用构建器生成的页面（§5–6）。

- **最近打开**最多保留十条路径，可以清空列表，也可以在「设置」里停止记录。
- **保存**时会在写入前和替换文件前检查磁盘内容。若原件被修改或删除，可另存、明确确认覆盖或取消。选「文件 → 从磁盘重新加载」时会先询问如何处理未保存的修改。
- **导出副本**保留当前文件及未保存标记。富文本默认另存为 RTF。转换成可能丢失格式的文件时会提醒用户。打开 Markdown、HTML 后直接存回原文件也需要确认。
- **恢复草稿**默认每分钟为改过的文档写一份独立的 RTF 恢复副本。「设置」中可选 1、3、5 分钟或关闭。异常退出后，不带文件启动会提示恢复，也可以从「文件 → 恢复草稿」进入。恢复的文档按未命名的新文档处理。正在其他窗口使用的草稿不会被取走。
- **偏好**包括窗口位置、缩放、换行方式、标尺、主题和打印页边距。设置和恢复副本保存在当前用户的应用目录，Windows 下为 `%LOCALAPPDATA%\TyWordpad`。恢复副本包含文档内容。
- **Windows 文件关联**仅在用户主动进入「设置 → 文件关联」并确认后，才将 TyWordpad 添加到当前用户的可用应用列表，并打开系统设置。每种扩展名的默认应用由用户在系统设置中选择。可以在同一子菜单移除注册。启动时不会注册或提示关联。

用 `TyWordpad.exe --defaults` 启动时不理会以前保存的状态：使用默认设置，没有最近文件，不提供恢复副本，退出时也不写入任何东西（图库截图就是这样拍的）。注销或关机时，未保存的修改会留成恢复副本，下次启动时提供恢复；关闭了自动恢复时，先保留副本再询问是否继续注销，选“否”则取消注销。LCL 在 Windows、Qt 和 Cocoa 上会通知注销；GTK2 和 GTK3 上不会，那里只有定时的恢复副本能起作用。

用 `TyWordpad.exe --demo` 启动，或选择“文件 → 示例文档 → 文字与边框”，可以打开一份可编辑的示例。选中高亮文字后点锁形按钮可解除保护。把左右方括号一起选中，点眼睛按钮可显示批注。“格式 → 字符位置”可以上移和下移文字。“设置”里可调整字数上限、回车换段、失焦隐藏选区和网址自动转链接。“文件 → 示例文档”中有拼写提示和剪贴板拦截演示，默认关闭。拼写示例只标记 `teh`、`recieve`、`adress` 三个单词。

选中单元格，在第一行工具栏选择线型，点右边的画笔选择边框颜色，再用边框按钮指定画哪几条边。线型预览会显示所选颜色。工具栏会记住线型、颜色和边框位置。「文件」菜单提供打印机设置、页面设置、打印预览（Ctrl+F2）和打印（Ctrl+P）。

## 2. 两层 API

### 2.1 Delphi 的样子(和 RichMemo 的方法)

从 Delphi 的 `TRichEdit` 或 Lazarus 的 RichMemo 搬过来的代码，大多能照原样编译：

- 文字和选区：`Lines`、`Text`、`SelStart`、`SelLength`、`SelText`、`CaretPos`、`SelectAll`、`Clear`。位置按字符(Unicode 码点)数，段落结束符算一个字符，类型是 `TTyRichPos`(`Int64`)。
- 格式：`SelAttributes`(选区的字符格式)、`DefAttributes`(没有自己格式的文字用什么显示)、`Paragraph`(选区碰到的段落的格式)，还有 RichMemo 的 `SetTextAttributes`、`GetTextAttributes`、`SetRangeParams`、`SetParaAlignment`、`SetParaMetric`、`SetParaNumbering`、`GetParaRange`、`SetParaTabs`。传入的范围正好是选区时，按选区的规则来——选中的是单元格就逐格设置，选区一头在表外时屏幕上显示选中的那几行整行设置；别的范围按字面处理。读的时候 `ConsistentAttributes` 说哪些属性整个选区都一样。Delphi 之外还有：`SelAttributes.SizeF`(半磅)、`Paragraph.ListLevel`、`ListStart`、`BulletText`(列表的级别、起始编号、项目符号)、带对齐方式和前导符的 `SetTab`(目录行用点状前导符)、`LineSpacingMultiple`(任意倍数：1.08、3)、`SpaceBefore` / `SpaceAfter`、`Shading`(段落底色)；控件上还有 `ApplyParagraphSpacing`(用户的段前段后间距)、`SetPageSetup`(纸宽和页边距)、`SetDefaultFormats` 和 `DocumentColor`(文档自己的底色)。编号的起始号:给 `Paragraph.NumberingStart`(`ListStart`)写一个数，选区里第一个列表项就从这个数开始一个新列表，其余的项接着往下编;写 0 让它们重新接着编，读到 0 表示这一项接着前一项编。
- 查找和替换：`FindText`、RichMemo 的 `Search`，还有自己的 `FindNext`、`ReplaceAll` 和它们在后台跑的版本 `FindNextAsync`、`ReplaceAllAsync`。
- 文件：`LoadFromFile`、`LoadFromStream`、`SaveToFile`、`SaveToStream`、`PlainText`。
- 其他：`Zoom`、`ReadOnly`、`Modified`、`Undo`、`Redo`、`CanUndo`、`CanPaste`、剪贴板的几个方法。

单位：字符和段落的成员(字号、缩进、间距、制表位)用磅，和 Delphi 一样；页面和表格的尺寸(`SetPageSetup`、构建器的 `PageSetup` 和 `Table` 列宽、`Document.Settings`)用缇，1 英寸 1440 缇，和文件里一样。

这一层的每一次写都是文档的一个命令，也就是一步撤销。它是给程序用的：`ReadOnly` 只挡用户，不挡这些调用。文档正在载入或保存的时候写会抛 `ETyRichEdit`。

能编译、做的事却和 Delphi 或 RichMemo 不一样的地方，逐条列在 [LCL 差异](../lcl-differences.md)的最后一节里。最常碰到的几条：

- 位置是字符，不是 UTF-16 单元，换行也只算一个；
- `Lines` 没有 published，窗体文件里不存内容；
- `Text :=`、`Clear` 和载入都清空撤销记录；
- 字号用磅，缩进用磅，和 Delphi 一样；内部存的是缇(1/20 磅)。

#### 输入、选区和字符属性

`MaxLength` 默认 0，表示不限。它按文档位置计数（一个 Unicode 码点、段落分隔符、对象或域标记各占一个位置）。输入、粘贴和拖放按替换选区后的总长度检查，超限时拒绝整个操作，原选区和撤销记录不变。调低上限不截断已有内容，仍可删除或替换成更短的文字。加载文件、程序给 `Lines` 或 `SelText` 赋值、撤销和重做不受此上限约束。

`WantReturns` 默认开启，关闭后回车和 Shift+回车交给窗体，Ctrl+回车仍然换段(和 VCL、LCL 的备忘框一样)。开启时回车换段、Shift+回车换行，Ctrl+回车交给窗体(比如默认按钮)，这一点和系统备忘框不同。`HideSelection` 默认关闭，开启后失去焦点时隐藏选区高亮，选区本身保留。`AutoURLDetect` 默认关闭，开启后在富文本中输入以 `http://`、`https://`、`ftp://` 或 `www.` 开头的网址，键入空格、制表符或换行就会生成链接（§7）。常用的中文标点和末尾的英文标点留在链接外。撤销一次可同时撤回分隔符和自动转换。

```pascal
RichEdit1.SelAttributes.&Protected := True;
RichEdit1.SelAttributes.Hidden := True;
RichEdit1.SelAttributes.Offset := 60;
```

三项可以分别设置，对应 `ConsistentAttributes` 的 `caProtected`、`caHidden`、`caOffset`。受保护的文字可以复制，用户不能改写，批量替换会跳过它。用 `SelAttributes.&Protected := False` 解除保护。要按次放行用户的修改，处理 `OnProtectChange(Sender: TObject; AStart, ALength: TTyRichPos; var AAllow: Boolean)`：用户的一次文字修改(输入、删除、粘贴、剪切、拖放、输入法提交)要改动受保护的文字时，控件在拒绝前询问一次，`AStart`、`ALength` 是这次修改的范围(长度 0 表示在 `AStart` 处插入)。设 `AAllow := True` 只放行这一次，仍是一个撤销步骤，剩下的文字照旧受保护，在受保护文字中间输入的字也受保护。程序给 `SelText`、`Lines` 赋值、撤销、重做和设置格式都不询问。没有处理程序时一律拒绝。一次操作只问一次：拖动移动受保护的文字时，问的范围是被移走的那段(源范围)，放下的位置不再另问；拖到另一个富文本控件时，在对方放入任何内容之前先问源控件，拒绝则两边都不变、拖放不算移动。自动转链接(`AutoURLDetect`)从不询问：要转换的网址碰到受保护的文字时就不转换，键入的字符照常处理。处理程序可能在用户的一次命令执行当中被调用(例如移动、表格操作)，不要在里面修改文档(改了的话这次修改按拒绝处理)。隐藏的文字不占显示宽度，仍在文档中，可按位置选中、复制和保存。隐藏不用于遮盖敏感内容。`Offset` 的单位是 twip（1/20 磅），按 RTF 精度舍入到最接近的半磅。60 上移 3 磅，负数下移，字号不变。RTF 对应 `\protect`、`\v`、`\upN` 和 `\dnN`。

**保护范围的兼容性。** 本控件保存和重新载入 RTF 时保留 `\protect`。实测 Word 16.0 另存为 RTF 会移除这个标记，再次载入后文字可以编辑。需要强制保护时，应用应另行记录保护范围并在载入后重新应用。

#### 剪贴板、拼写和打印

`OnCopy`、`OnCut`、`OnPaste` 各自在默认操作前调用，签名均为 `(Sender: TObject; var AHandled: Boolean)`。应用程序处理后将 `AHandled` 设为 True，控件就不再读写剪贴板或改动选区。事件处理过程中再调用同一个操作，执行的是控件自己的默认操作，不会再次触发这个事件；调用别的操作仍会触发它自己的事件。例如只粘贴纯文本：

```pascal
procedure TForm1.RichEdit1Paste(Sender: TObject; var AHandled: Boolean);
begin
  AHandled := True;
  RichEdit1.PasteFromClipboard(rpaText);
end;
```

`OnSpellCheck(Sender: TObject; const AWord: string; var AMisspelled: Boolean)` 在绘制时检查行内的词。应用程序自行查词，返回 True 的词下方显示波浪线。回调只判断拼写，不修改控件。波浪线不进入撤销记录、RTF 和打印结果。交给回调的词按拼写的规则切分：两个字母之间的撇号(`'` 或 `’`)留在词里，所以 `isn't`、`I’m` 是一个词；零宽不连字(U+200C，波斯文常用)、零宽连字(U+200D)、U+2060、中点(U+00B7，加泰罗尼亚文 `col·lecció`)和软连字符(U+00AD)算在词里；中文、日文、韩文等不用空格的文字以标点分词，标点不进词，`你好，世界。` 给出 `你好` 和 `世界`；双击选词和查找的“全字匹配”仍按原来的规则。更新词典后调用 `SpellingChanged`，控件重画并重新询问。回调抛出异常时，这次绘制照常完成(不画波浪线)，控件在绘制结束后通过排队的调用交给 `Application.HandleException` 报告一次，之后不再询问，直到调用 `SpellingChanged` 或重新赋值事件。波浪线的颜色是主题令牌 `--richedit-spelling`(默认 `var(--danger)`)，两种外观都用它。

页面设置、打印预览和打印：把 `TTyRichEditPrinter`（组件面板 TyControls Dialogs 页，在几个打印对话框旁边）放到窗体上，设置它的 `RichEdit`，几个菜单命令就共用它的设置。在代码里创建时，`uses` 中要加入主包的 `tyControls.Print.RichEdit.Preview` 单元。

```pascal
// 窗体上已放 RichEditPrinter1，并在对象查看器中设 RichEdit = RichEdit1。
procedure TForm1.PreviewClick(Sender: TObject);
begin
  RichEditPrinter1.Title := '文档标题';
  RichEditPrinter1.Preview;
end;
```

- 对象查看器中可设置 `MarginLeft`、`MarginTop`、`MarginRight`、`MarginBottom` 和 `Units`，含义与页面设置对话框相同，默认各为 2540（百分之一毫米，即 25.4 毫米）。页边距是以 `Units` 为单位的数值，修改 `Units` 不会换算这些数值，所以请在设置 `Units` 之后再设置页边距。`DocumentMargins` 默认为 True，此时左右边距每次都取文档自己的设置，之后载入的文档会带来它的边距。设置 `MarginLeft` 或 `MarginRight`（无论通过组件、`PageDialog` 还是 `PageSetup`）都会关闭 `DocumentMargins`。页边距属于打印组件，不修改 RTF。设备的不可打印边缘是最小页边距。
- `PrinterSetup` 选择打印机、纸张、纸盒和方向。驱动给不出尺寸的纸张（如卷纸）按文档的纸张打印。
- `Preview` 支持整页、适合页宽、缩放、输入页码、Page Up / Page Down 和 Esc。整页模式下用滚轮翻页，按住 Ctrl 滚动可缩放。调整纸张、方向或边距后会重新分页。没有安装打印机时，按文档纸张尺寸预览。
- 没有安装打印机时，`Print` 立即提示。它打开打印对话框，可打印全部、当前页、页码范围或选中内容。直接打印以光标所在页为当前页，从预览打印以显示页为当前页；对话框改了纸张时，按新的分页重新找到这一页。选中内容保留富文本格式并单独分页。驱动不能自行打印多份时，由打印任务逐份发送，是否逐份打印按打印对话框的设置。`Preview` 和 `Print` 仅在发送打印任务后返回 True。
- 计算页数和打印超过半秒时，显示带“取消”按钮的进度窗口。计算页数时取消，什么也不打印；打印时取消，在两页之间中止打印任务。重写虚方法 `Progress` 可以用自己的方式显示进度。
- `OnDrawPage(Sender; ACanvas; const ASheet; APage, APageCount)` 在每页正文画完后调用。`ACanvas` 是整张纸（`ASheet.Width` x `ASheet.Height` 像素，分辨率 `ASheet.PPI`，原点在纸的左上角，正文位于 `ASheet.Content`）。它画的内容在预览中可见，也会打印出来。页码是文档中的页码，只打印部分页时也一样；打印选中内容时，页码按选中内容自己的分页计算。画布可以画到设备的不可打印边缘，预览中能看到，但打印机会把这部分裁掉。文档自带的页眉页脚（RTF `\header`、`\footer`）保存在文件中，但不打印，请改用这个事件。

```pascal
procedure TForm1.RichEditPrinter1DrawPage(Sender: TObject; ACanvas: TCanvas;
  const ASheet: TTyRichPrintSheet; APage, APageCount: Integer);
var
  s: string;
begin
  s := Format('第 %d 页，共 %d 页', [APage, APageCount]);
  ACanvas.Font.Height := -Round(9 * ASheet.PPI / 72);
  ACanvas.Brush.Style := bsClear;
  ACanvas.TextOut((ASheet.Width - ACanvas.TextWidth(s)) div 2,
    ASheet.Content.Bottom + (ASheet.Height - ASheet.Content.Bottom - ACanvas.TextHeight(s)) div 2, s);
end;
```

- 分页方式与文字处理软件一致。每个手动分页符（RTF `\page`，即 Word 中的 Ctrl+Enter）都开始新的一页，与 Word 的打印结果相同；同一段中分页符后面的文字从新的一页开始。连续两个分页符之间留一张空白页；文档以分页符开头时，第一页为空白页；以分页符结尾时，最后一页为空白页。分节符（`\sect`）也是分页符，除非下一节是连续节（`\sbknone`）。设了“段前分页”（`\pagebb`）的段落从新的一页开始。设了“与下段同页”（`\keepn`）的段落，如果它、紧随其后的同类段落和再下一段的第一行放不下，就整体移到下一页。设了“段中不分页”（`\keep`）的段落，只要一页放得下，就整段移到下一页。“段前分页”和各种“同页”规则不会产生空白页：第一段设了 `\pagebb` 时不起作用；“与下段同页”的段落如果下一段设了段前分页，就留在原处。表格单元格中的分页符被忽略，与 Word 相同；隐藏文字中的分页符也不分页。不做孤行控制。普通段落按行分页，能放进一页的表格行保持完整，超过整页的一行、图片或表格行分片输出。超过屏幕排版上限（100,000 个字符）的长段落也完整打印，最多 2,000,000 个字符（`CRichPrintMaxParaChars`）。更长的段落在开始打印前就会被拒绝，抛出 `EPrinter`，消息中给出段落序号和长度。
- 预览和输出使用相同的分页与绘制逻辑。超过正文宽度的表格，以及含有超宽图片的段落，整体按比例缩小。预览时只缓存当前页的显示图像。
- 输出为位图：每页是一张整页位图，分辨率最高 300 dpi（纸张很大时更低），而不是在打印机上直接绘制文字和线条。在高于 300 dpi 的打印机上，文字比文字处理软件打印的略软。打印成 PDF 时，页面是图片，文字无法选择和搜索。每页以图片形式送入打印队列，打印任务较大。

要直接输出全文，在 `uses` 里加 `tyControls.Print.RichEdit`，选择打印机后调用 `RichEdit1.Print('文档标题')`。它按当前打印机的可打印区域排整个文档，使用最高 300 dpi 的位图逐页输出，不受窗口大小、滚动、缩放或选区影响。应用程序也可调用 `TyRichRenderPages(RichEdit1, Width, Height, PPI, @Page)` 接收各页，宽高单位为像素。回调 `Page(ANumber: Integer; APage: TBGRABitmap)` 从第 1 页开始，位图只在回调中有效。分页方式同上。

### 2.2 文档和命令

底下是文档模型 `Document`(`TTyRichDocument`，单元 `tyControls.RichEdit.Model`)。对它的每一次修改都是一个命令对象，交给 `Document.Execute`：插入文字 `TTyRichInsertText`、删除 `TTyRichDelete`、字符格式 `TTyRichSetCharFormat`、段落格式 `TTyRichSetParaFormat`、对象 `TTyRichInsertObject`、表格的 `TTyRichInsertTable`、`TTyRichInsertRow` 等等(单元 `tyControls.RichEdit.Commands`)。命令只记下改动(片段的引用、旧值)，从不复制整篇文档。`Document.BeginUpdate` / `EndUpdate` 中间的命令合成一步撤销；控件的 `BeginEdit` / `EndEdit` 也是这样，还把选区放回去。

用户的操作是另一组方法：`ApplyCharacterFormat`(工具栏的粗体、字体框)、`ApplyParagraphFormat`(对齐、缩进，标尺用的也是它)、`InsertTable`、`InsertRow`、`DeleteColumn`、`InsertPictureFromFile`。它们像按键一样：只读或禁用时什么都不做，被拒绝时通过 `OnEditRefused` 告诉一次，不抛异常。`FindNext`(用户的查找下一个)也是这一组的，但它不改文档，只读时照样能用。和格式 API 的区别就在这里：`SelAttributes` 是程序的写，不管只读，被拒绝时抛 `ETyRichEdit`。每个操作都有对应的 `Can…`(`CanFormatCharacters`、`CanFormatParagraphs`、`CanInsertTable`、`CanInsertPicture`、`CanUndo` ……)，回答这个操作现在会不会被接受，工具栏拿它来变灰。它们不需要排版，读的东西有上限：选区里从第一段起最多 `CRichFormatQueryParas` 段，每段查一下域的深度和所在的单元格。

## 3. 标尺 `TTyRichEditRuler`

放在富文本上面，`RichEdit` 指向它。标尺显示插入点所在段落的首行缩进、其他行的缩进(悬挂缩进)、右缩进和制表位，刻度是厘米或英寸(`MeasureUnit`，默认跟系统)，跟着缩放、屏幕 PPI 和水平滚动走。插入点在表格里时，零点是单元格文字的左边。

拖动标记时富文本里出现一条竖线，表示文字会到哪里；按四分之一个单位吸附，按住 Alt 不吸附；Esc 取消。松手是一个命令、一步撤销(通过 `ApplyParagraphFormat`)。在标尺空白处双击加一个左对齐的制表位，把制表位拖出标尺就删掉它。标尺显示段落格式要从哪一段改起的那一段(和 `Paragraph` 读的、拖动改的是同一段)：没选东西时是插入点所在的段落，选了几个段落时是第一个，拖动把那一个值给所有选中的段落。只读、禁用、载入中、没连富文本时，或者在域的结果里、含嵌套表格的行里(`CanFormatParagraphs` 说不行的地方)，标记变灰，拖不动。标尺从不拿焦点。

## 4. 动作 `tyControls.RichEdit.Actions`

一套现成的动作，放进 `TActionList`(IDE 的动作列表编辑器里在"TyControls Rich Edit"分类下)，菜单项、`TTySpeedButton` 或别的控件连上就能用：

| 动作 | 标题 | 快捷键 | Enabled 问的是 | Checked 问的是 |
|---|---|---|---|---|
| `TTyRichEditCut` / `Copy` / `Paste` | 剪切 / 复制 / 粘贴 | Ctrl+X / C / V | `CanCut` / 有选区 / 剪贴板里有能粘贴的东西 | — |
| `TTyRichEditSelectAll` / `Delete` | 全选 / 删除 | Ctrl+A / — | 文档里有文字 / 有选区且不是只读 | — |
| `TTyRichEditBold` / `Italic` / `Underline` | 粗体 / 斜体 / 下划线 | Ctrl+B / I / U | 用户这里能不能改格式 | 整个选区都有这个样式 |
| `TTyRichEditStrikeOut` | 删除线 | — | 同上 | 同上 |
| `TTyRichEditSuperscript` / `Subscript` | 上标 / 下标 | — | 同上 | 整个选区都是上标 / 下标 |
| `TTyRichEditFontName` | 字体 | — | 同上 | 整个选区都是 `FontName` 这个字体 |
| `TTyRichEditFontSize` | 字号 | — | 同上，且 `Size` 大于 0 | 整个选区都是 `Size` 磅 |
| `TTyRichEditFontGrow` / `FontShrink` | 增大字号 / 减小字号 | Ctrl+Shift+. / , | 同上，且还有下一档 | — |
| `TTyRichEditTextColor` / `HighlightColor` | 文字颜色 / 突出显示 | — | 同上 | — |
| `TTyRichEditClearFormat` | 清除格式 | Ctrl+空格 | 同上 | — |
| `TTyRichEditAlignLeft` / `Center` / `Right` / `Justify` | 左对齐 / 居中 / 右对齐 / 两端对齐 | Ctrl+L / E / R / J | 同上 | 选区碰到的段落都是这种对齐 |
| `TTyRichEditBullets` / `Numbering` | 项目符号 / 编号 | Ctrl+Shift+L / — | 同上 | 这些段落都是这种列表 |
| `TTyRichEditIndentIncrease` / `Decrease` | 增加 / 减少缩进(选区里全是列表项时：降一级 / 升一级) | — | 同上 | — |
| `TTyRichEditLineSpacing` | 行距 | — | 同上 | 这些段落都是 `Spacing` 这种行距，设了 `Multiple` 时是那个倍数 |
| `TTyRichEditParagraphSpacing` | 段落间距 | — | 同上，且设了 `Before` 或 `After` | 这些段落的段前 / 段后就是给的值 |
| `TTyRichEditInsertPicture` | 图片... | — | `CanInsertPicture` | — |
| `TTyRichEditInsertTable` | 表格 | — | `CanInsertTable` | — |
| `TTyRichEditInsertLink` / `RemoveLink` | 链接... / 取消链接 | — | `CanInsertLink` 或 `CanEditLink` / `CanEditLink` | — |
| `TTyRichEditInsertRowAbove` / `RowBelow` | 在上方 / 下方插入行 | — | `CanInsertRow` | — |
| `TTyRichEditInsertColumnLeft` / `ColumnRight` | 在左侧 / 右侧插入列 | — | `CanInsertColumn` | — |
| `TTyRichEditDeleteRow` / `DeleteColumn` / `DeleteTable` | 删除行 / 列 / 表格 | — | `CanDeleteRow` / `CanDeleteColumn` / `CanDeleteTable` | — |
| `TTyRichEditSelectCell` / `SelectRow` / `SelectColumn` / `SelectTable` | 选择单元格 / 行 / 列 / 表格 | — | `CanSelectCells` | — |
| `TTyRichEditClearCells` | 清除单元格内容 | — | `CanClearCells` | — |
| `TTyRichEditMergeCells` / `SplitCell` | 合并单元格 / 拆分单元格...(合并过的格子拆成它占的列和行，否则 `Columns` × `Rows`；先触发 `OnChooseSize`，带上格子自己占的列数和行数) | — | `CanMergeCells` / `CanSplitCell` | — |
| `TTyRichEditCellShading` | 底色 | — | `CanFormatCells` | — |
| `TTyRichEditCellBorders` | 边框 | — | `CanFormatCells` | — |
| `TTyRichEditCellPadding` | 单元格内边距 | — | `CanFormatCells` | — |
| `TTyRichEditCellVAlign` | 单元格对齐 | — | `CanFormatCells` | 选中的每个格子(没选就是插入点所在的格)都是 `Align` |
| `TTyRichEditTableAlign` | 表格对齐 | — | `CanFormatCells` | 表格的行都是 `Align` |
| `TTyRichEditTableProperties` | 表格属性... | — | `CanFormatCells` | — |
| `TTyRichEditAutoFitColumn` / `FitTableToWindow` / `DistributeColumns` | 列宽适应内容 / 表格适应窗口 / 平均分布各列 | — | `CanResizeColumns` | — |
| `TTyRichEditDistributeRows` | 平均分布各行 | — | `CanResizeRows` | — |
| `TTyRichEditFind` | 查找... | Ctrl+F | 控件可用 | — |
| `TTyRichEditReplace` | 替换... | Ctrl+H | 用户这里能不能改 | — |
| `TTyRichEditUndo` / `Redo` | 撤销 / 重做 | Ctrl+Z / Y | `CanUndo` / `CanRedo` | — |
| `TTyRichEditZoomIn` / `ZoomOut` / `ZoomReset` | 放大 / 缩小 / 100% | Ctrl+加号 / 减号 / 0 | 还没到缩放的上限 / 下限 | 100%：缩放是 100 |

"用户这里能不能改格式"是控件自己的回答(`CanFormatCharacters`、`CanFormatParagraphs`：不是只读、可用、文档不在载入或保存、不在更新中，而且选区不全在域的结果里、不全在含嵌套表格的行里)。动作不加自己的规则：显示什么由控件回答，做什么也走控件给用户的那扇门，所以每个动作就是一步撤销，名字和格式 API 的一样，被拒绝时控件通过 `OnEditRefused` 告诉，和按键被拒一样。

- **标尺**只在 `CanFormatParagraphs` 说可以的地方能拖：域的结果里、含嵌套表格的行里，标记是灰的，按下去也不开始拖动。
- **作用于哪个富文本**：设了 `RichEdit` 就是它(别的窗体上的也行)；没设就是有焦点的那个 `TTyCustomRichEdit`；都没有就变灰。
- **字符样式**通过 `ApplyCharacterFormat` 写：没选东西时，它决定接下来打的字是什么格式，不算一步撤销。在域的结果里、含嵌套表格的行里，格式动作是灰的；插入图片也一样。
- **剪贴板动作**就是文字菜单的那几个(`CutToClipboard`、`CopyToClipboard`、`PasteFromClipboard`、`SelectAll`、`ClearSelection`)，能不能用的回答和编辑框自己的右键菜单一样。
- **字体和字号**:`TTyRichEditFontName` 设 `FontName`,`TTyRichEditFontSize` 按整磅设 `Size`(字号框要给半磅，可以通过 `ApplyCharacterFormat` 写 `SizeHalfPt`)。增大、减小字号从选区的字号走到常用字号表(8、9、10、11、12、14 …… 72)的下一档。
- **颜色**:`TTyRichEditTextColor`、`TTyRichEditHighlightColor` 套用自己的 `Color`(默认红色、黄色;`clDefault` 是"自动"颜色：文档外观里是纸上的墨色(`--paper-ink`)，随主题外观里是主题的文字颜色，见 §6.1;`clNone` 是不突出显示)。先触发 `OnChooseColor`：程序可以在这里问用户(用本库的 `TySelectColor`)、改颜色或者取消；选中的颜色记下来，下次接着用。
- **清除格式**把选区里字符的格式恢复成默认：字体、字号、样式、上下标和颜色；段落格式不动。
- **行距**给选区碰到的段落设 `Spacing`(单倍、1.15、1.5、双倍)，`Multiple` 大于 0 时设成那个倍数(任意倍数，比如 1.08、3);和对齐一样，一种行距一个动作。**段落间距**设段前 `Before`、段后 `After`(磅，精确到缇，7.5 也行；默认 -1，表示那一边不动)，可以只设一边，也可以两边都设——Word 菜单里的 0、6、12 磅就是这样；段落正好是这些磅数时打勾。行高和 Word 的排法一致：单倍是字体自己的行高(西文字体是字高加上字体要求的行间空隙，空隙在文字上方；宋体、微软雅黑这类东亚字体是字高的 1.3 倍，多出的部分上下各一半),1.15、1.5、双倍是它的倍数，多出的高度在文字下方；小于 1 的倍数把整行按比例压低，上下一起少，字照原样画全、会压到上一行上(最小 0.1 倍)；“最小值”不足时补在文字上方；固定行距就是那个值，基线在行高的五分之四处。段前、段后间距在行的外面。每一行的高度取整到设备像素，所以长文本可能比 Word 里短百分之一左右。
- **链接**:`TTyRichEditInsertLink` 通过 `OnGetLink` 询问地址和文字(没有处理程序就什么都不做：由程序去问用户)；插入点在链接里时改这个链接(`SetLink`)，否则新建一个(`InsertLink`)。`TTyRichEditRemoveLink` 就是 `RemoveLink`。见 §7。
- **表格操作**在插入点所在行的上方或下方插入一行，在所在列的左侧或右侧插入一列——选中了单元格时，盖到几行(几列)就插几行(几列)——或者删除这些行、这些列、整个表格；插入点进到新的行或列。控件说不行的地方就是灰的(不在表格里、含嵌套表格的表格)。
- **缩进**把插入点所在段落的首行移到下一个(上一个)半英寸处，不越过左边距；选了几个段落时都移到那个位置，各自保留自己的悬挂距离(和标尺的规则一样)。选区碰到的段落全是列表项时，改的是列表级别：增加缩进降一级、减少缩进升一级(0 到 8 级，缩进跟着移半英寸，一步撤销),编号照规则重排——内层的项从 1 开始，外层列表在它后面接着编;已经在 0 级时减少缩进什么也不做，和 Word 一样。选中表格的单元格时，这些段落是选中单元格里的段落(和段落格式一样按矩形算);表格里的 Tab 仍然在单元格之间移动，从不改列表级别。
- **插入表格**插入 `Rows` × `Columns`(默认 3 × 3)。插入前触发 `OnChooseSize`，程序可以在这里问用户，改大小，或者取消。
- **表格的格式和尺寸**(§8):`TTyRichEditCellShading` 给选中的单元格(没选就是插入点所在的格)设 `Color`(`clNone`：无底色);`TTyRichEditCellBorders` 设 `Preset`，线是 `LineStyle`、`LineWidth`(缇，Word 的 ½ 磅是 10)、`LineColor`(`clDefault`：自动)——先触发 `OnBeforeExecute`，程序可以在这里改预设和线，或者取消;`TTyRichEditCellPadding` 设 `PadLeft` … `PadBottom`(缇，-1 表示这一边不变);`TTyRichEditCellVAlign` 设 `Align`;`TTyRichEditTableAlign` 设表格的 `Align`，缩进不变。和对齐一样，一个值一个动作：示例里有三个 `TTyRichEditCellVAlign`、三个 `TTyRichEditTableAlign`，每个预设一个 `TTyRichEditCellBorders`。`TTyRichEditTableProperties` 自己什么都不做：它的 `OnBeforeExecute` 拿到选区的值(`GetTableProperties`，框线也在里面)和 `Uniform`——整个选区里一样的字段，其余是混合的；程序在这里弹自己的窗体(包里没有现成的；示例的 `utableform.pas` 可以照抄),把用户改过的值填回去并在 `Changed` 里列出，动作只应用这些(框线一起),一步撤销；什么都没改就什么都不做。`TTyRichEditAutoFitColumn`、`FitTableToWindow`、`DistributeColumns`、`DistributeRows` 就是控件里同名的成员，`TTyRichEditSelectCell`、`SelectRow`、`SelectColumn`、`SelectTable` 是四个选择方法(§8)。选区是哪种对齐，对应的对齐动作就打勾，菜单上能看出当前的对齐。
- **插入图片**用本库自己的打开对话框(`Dialog`，一个 `TTyOpenPictureDialog`)，过滤器是控件能读的格式(`TyRichPictureFilter`：LCL 能读的图片都行，PNG 和 JPEG 原样保存字节，其他转成 PNG；不收 WMF、EMF)。
- **查找、替换**显示本库自己的查找、替换对话框(`Dialog`)。"查找下一个"就是控件的 `FindNext`(区分大小写、全字匹配、向上向下，到头了从另一头接着找)；"替换"替换选中的那个匹配再找下一个；"全部替换"是 `ReplaceAll`，一步撤销，`OnReplaced` 告诉替换了几处。没找到时触发 `OnNotFound`，没有处理程序就弹本库的消息框。替换的方法属于程序那一层，不挡只读，所以动作只在用户能改的地方替换。
- **快捷键**是动作的默认值，可以改。同一个键不会两边都处理：LCL 先把键交给有焦点的控件，富文本自己处理 Ctrl+Z、Ctrl+Y(撤销、重做)，动作的 Ctrl+Z、Ctrl+Y 只在焦点不在富文本上、又设了 `RichEdit` 的时候起作用；Ctrl+B 这类富文本不处理的键归动作。

**更新的代价。** 程序空闲时 LCL 会更新每个动作，一个动作连着菜单项和按钮时还不止一次。动作不每次都去问控件：每个富文本有一份记录(`TTyRichEditActionState`)，它在选区、内容、格式、视图、只读或可用状态变了以后问控件一次——听的是标尺也在听的通知(`AddHandlerOnParagraphView`)，不是程序的事件——所有动作都读这份记录。所以不管选区多长、文档多大，一轮空闲更新都不问控件——剪贴板的五个动作除外：它们每次更新都问控件的文字回答(`TeHasSelection`、`TeHasText`、`TeIsReadOnly`)，和 LCL 自己的编辑动作一样；粘贴问 `CanPaste`，它要看系统剪贴板上有哪些格式。变了以后那一次要问格式 API 整个选区是不是一致：控件给这一步设了上限(约 30 毫秒的遍历，超出部分按"不一致"算)，还按选区和内容记住答案。100 MB 全选时的实测见 §10。

## 5. 用代码搭内容

不是文件的页面——首页、帮助页、一段"新功能"说明——用构建器 `TTyRichBuilder`(单元 `tyControls.RichEdit.Builder`)来写。调用的顺序就是页面的顺序，每个调用都返回构建器本身，可以连着写：

```pascal
uses tyControls.RichEdit, tyControls.RichEdit.Builder, Graphics;

procedure ShowWelcome(Rich: TTyRichEdit);
var
  B: TTyRichBuilder;
begin
  B := Rich.NewBuilder;              // the document's own defaults; yours to free
  try
    B.Font('', 20).Bold.Text('Welcome');
    B.Paragraph.Reset.Text('Read the ').Link('guide', '#guide')
      .Text(' or visit ').Link('the Lazarus site', 'https://www.lazarus-ide.org/').Text('.');
    B.Paragraph.Bullet.Text('A point');
    B.Paragraph.Bullet(1).Text('a point under it');
    B.Paragraph.Shading(TColor($00D7F4FF)).Text('A note on a light yellow ground.');
    B.Table([2160, 5040]);
    B.Cell.Bold.Text('Name').Cell.Text('What it is').Reset;
    B.Row.Cell.Text('Builder').Cell.Text('Content made from code');
    B.EndTable;
    B.Paragraph.SpaceBefore(12).Bookmark('guide').Bold.Text('The guide').Reset;
    B.Paragraph.Text('A "#guide" link jumps here by itself.');
    Rich.SetContent(B);              // a new content; AppendContent, InsertContent add to it
  finally
    B.Free;
  end;
end;
```

这个过程原样放在 `examples/classic/richedit/upagesample.pas` 里，跟着示例一起编译。那个单元的其余部分搭了一个更长的页面——一张图片、一个链接组成的目录、带第二级的列表、带点状前导符的制表位、一段带底色的提示、一个表格——示例的"示例文档 > 用代码搭的页面"打开的就是它。

**构建器怎么记格式。** 它记着当前的字符格式和正在搭的这一段的段落格式。字符方面的调用(`Font`、`Bold`、`Italic`、`Underline`、`StrikeOut`、`Superscript`、`Subscript`、`Color`、`Highlight`)改的是之后加进来的内容的格式；`Reset` 回到文档的默认格式。段落方面的调用(`Align`、`Indent`、`Spacing`、`SpaceBefore`、`SpaceAfter`、`LineSpacing`、`LineSpacingExact`、`Tab`、`Bullet`、`Numbered`、`Shading`)改的是正在搭的这一段。第一段一开始就有；`Paragraph` 结束这一段、开始下一段，下一段用默认的段落格式，字符格式保持不变。字号、缩进、间距用磅；表格的列宽用缇(1 英寸 1440 缇)。

- **文字**:`Text`(`#9` 是制表符,`#10` 是段内换行)。
- **列表**:`Bullet(级别, 符号)`、`Numbered(级别, 起始编号)`;0 级是最外层(最深 8 级),每一级有自己的悬挂缩进。给了起始编号的项从这个号开始一个新列表，不给(0)就接着同一级的前一项编：`Numbered(0, 5)`、`Numbered`、`Numbered` 是 5、6、7,后面再来一个 `Numbered(0, 1)` 又是 1;内层的项跟在外层的项后面从 1 开始。
- **制表位**:`Tab(位置, 对齐, 前导符)`，比如目录行用 `Tab(300, rtaRight, rtlDot)`。
- **链接和书签**:`Link(文字, 地址)`——文字在前，按页面的阅读顺序，和 `Text` 一样；控件的 `InsertLink(地址, 文字)` 地址在前，因为文字可以不给——`Bookmark(名字)`(一个点)、`BookmarkStart` / `BookmarkEnd`(一段范围)。指向 `'#名字'` 的链接点了就跳到那个书签，不用写代码(见 §7)。链接要包含好几段文字或一张图片(徽章)时，把内容放在 `LinkStart(地址)` 和 `LinkEnd` 之间：其中每段文字都加下划线，其中的图片点击时也跟随链接，`LinkEnd` 之后的格式回到 `LinkStart` 之前的样子；两者之间什么都没有时显示地址。链接在开始的段落里结束，也不能套另一个链接：链接未结束时调用 `Paragraph`、`Cell`、`Row`、`EndTable` 或 `MakeDocument`，没有 `LinkStart` 就调 `LinkEnd`，或在链接里再调 `Link` / `LinkStart`，都会报错。
- **图片**:`Picture` 可以来自 `TGraphic`、文件、流、图像列表加下标,`PictureResource` 来自程序的资源；大小用磅，给 0 就是它自己的大小(按 96 dpi 算像素)。PNG 和 JPEG 原样保存字节，其他格式转成 PNG。
- **表格**:`Table(列宽)`(空数组就是平分正文宽度)，每个单元格的内容前面先 `Cell`(合并的格子用 `Cell(colSpan, rowSpan)`),`Row` 开始下一行(也可以给行高和它的规则),`EndTable` 结束；单元格里有 `Shading`、`CellBorders`、`CellPadding`、`CellVAlign`，表格有 `TableAlign`(§8，有例子)。每一行的单元格加上被跨格盖住的位置必须正好填满各列。紧跟在 `EndTable` 后面的 `Paragraph` 就是表格后面的那一段，不会多出一段。
- **样式**:`DefineStyle(名字)` 把当前的字符格式和段落格式记在一个名字下,`Style(名字)` 两样一起套用。它们只是搭页面时的方便，不会进文档。
- **文档自己的设置**:`PageSetup(纸宽, 左边距, 右边距)` 和 `DocumentColor(颜色)` 只有 `SetContent` 会用。

调用的地方不对——表格外面调 `Cell`、单元格里再建表格、Word 不接受的地址或书签名、读不了的图片——会抛 `ETyRichEdit`，消息里写着是哪个调用("TTyRichBuilder.Cell: …")。

**放进控件的三种方式。** 三个都是代码对文档的修改，不看 `ReadOnly`，所以只读的页面也能用。构建器还是你的，内容不变，可以再放一次。文档还在载入时，`SetContent` 结束载入、换掉文档；正在保存时抛 `ETyRichEdit`。`AppendContent`、`InsertContent` 遇到正在载入或保存的文档时抛 `ETyRichEdit`。

| 调用 | 做什么 |
|---|---|
| `SetContent(B)` | 换成新内容，和载入文件一样：撤销历史清空,`Modified` 为 False，插入点在开头,`PageSetup` / `DocumentColor` 生效。 |
| `AppendContent(B)` | 内容接在最后一段后面，一步撤销。最后一段有内容就保持不变；是空段的话，内容的第一段占它的位置。 |
| `InsertContent(Pos, B)` | 内容插在 `Pos`，一步撤销。在段首就把各段整段插在这一段前面；在段中按粘贴的规则插入；在表格单元格里，各段都成为这个单元格的段落(构建器里的表格变成文字)。 |

**代价。** 构建器只做记录：每种格式在池里只存一份，搭的时候什么都不测量、不排版。放进控件时也不排版；下一次绘制时排一次版、画一次。在开发机上，一万段带格式的内容(加粗的词，每十段一个链接)搭好并用 `SetContent` 放进去，大约 100 毫秒。

**做不到的。** 单元格里建表格会被拒绝。

## 6. 当展示页用

富文本控件可以用来展示页面，而不是编辑：首页、导航页、帮助页，不用再加载一个 HTML 浏览控件。下面这些属性让它变成展示页：

| 属性 | 作用 |
|---|---|
| `ReadOnly` | True：用户不能输入、不能修改；代码照样能写。 |
| `CaretWhenReadOnly` | False:`ReadOnly` 时不显示插入点。选区照常画。 |
| `AllowSelection` | False：用户选不了任何东西——不能拖选、双击，不能 Shift+方向键，Ctrl+A 和复制不起作用；指针在文字上是箭头，在链接上是手形。同时是 `ReadOnly` 时，右键不弹控件自己的菜单(里面每一项都会是灰的)；`PopupMenu` 和 `OnContextPopup` 和别的控件一样能用。 |
| `FocusOnClick` | False：点击不拿焦点(滚轮和链接照常)；再把 `TabStop` 设成 False，就永远不会拿到焦点。 |
| `ScrollBars` | `ssNone`：从不显示自己的滚动条；按键照样能滚，滚轮交给父控件。其他值只在内容放不下时才显示滚动条。滚轮只在控件能滚的方向上归控件(那个方向可以有滚动条，内容又放不下)——滚到头了也还是它的；否则交给父控件，所以放在滚动框里的页面跟着滚动框滚。Ctrl+滚轮总是缩放。 |
| `AutoHeight` | True：内容、宽度、缩放、PPI 或主题变了，`Height` 就跟着 `ContentHeight` 变(受 `Constraints` 限制)。`Align`(`alClient`、`alLeft`、`alRight`)或上下两个锚点决定高度时，它不起作用；内容尺寸还是估计值时(`ContentSizeIsEstimate`：文件还在载入，或者段落多于整篇测量的数目)也不起作用——控件保持现在的高度。它设的高度不超过 `CRichAutoHeightLimit`(32,000 像素)：远超这个值窗口就出错。它是给页面用的，不是给文件用的：控件保留一块和自己一样大的绘制表面，一个页面占宽 × 高 × 4 字节；比这个上限还长的文档，应该放在自己滚动的控件里。 |

`ContentHeight`、`ContentWidth` 是在当前宽度、缩放和主题下内容需要的客户区像素；`ContentSizeIsEstimate` 说明它们是不是估计值(没有整篇排版的大文档)。每次变化触发一次 `OnContentSizeChange`。

两种常用组合，和示例的页面窗体(`examples/classic/richedit/upageform.lfm`)一样：

- **帮助页**——能阅读、选中、复制，自己滚动：`ReadOnly := True; CaretWhenReadOnly := False;`,`Align := alClient`。`AllowSelection` 和 `ScrollBars` 保持默认值(True、`ssBoth`)。
- **首页**——高度跟着内容，放在 `TTyScrollBox` 里，和别的控件一起作为一整页滚动：`ReadOnly := True; CaretWhenReadOnly := False; AllowSelection := False; FocusOnClick := False; TabStop := False; ScrollBars := ssNone; AutoHeight := True;`，在滚动框里 `Align := alTop`。`FocusOnClick` 为 False 让点击不拿焦点；`TabStop` 为 False 让 Tab 不停在它上面——首页两个都要。鼠标在页面上滚滚轮，滚动的是滚动框；右键不弹页面自己的菜单。`AcceptDrops` 仍是 True：拖到页面上的文件归控件(它是只读的，什么都不发生)，到不了窗体——窗体要接收拖进来的文件时，把它设成 False。

**页面上的链接。** 只读的页面，或者 `AllowSelection` 为 False 的页面，左键单击(或中键单击)链接就触发 `OnLinkClick`；可编辑的页面要 Ctrl+单击，和 Word 一样。控件自己从不打开地址：网址在 `OnLinkClick` 里打开(`OpenURL`)。指向 `'#名字'` 的链接由控件自己跟过去(`FollowBookmarkLinks`，默认 True)：书签所在的那一行来到视图顶部，已经在视图上面三分之一里的就不动。首页上的富文本高度就是内容的高度，它自己没有可滚的；要动的是外面的滚动框，可以在 `OnFollowLink` 里做：

```pascal
procedure TPageForm.HomeFollowLink(Sender: TObject; const AName: string; var AAllow: Boolean);
var
  s, e: TTyRichPos;
  r: TRect;
begin
  AAllow := False;
  if not HomeRich.FindBookmark(AName, s, e) then Exit;
  r := HomeRich.PositionRect(s);
  HomeBox.ScrollTo(0, HomeBox.ScrollY + HomeRich.Top + r.Top);
end;
```

**主题。** 这一段说的是随主题外观(`ColorMode = rcmTheme`，见 §6.1；默认的文档外观是白纸黑字，不随主题变)。"自动"颜色的文字用主题的文字颜色画，没有自己颜色的链接用主题的链接颜色画，所以用构建器搭的页面会跟着皮肤和深色模式变。页面自己指定的颜色(一个红字、一段底色、`DocumentColor`)不变；落在这些颜色上的"自动"颜色文字，从主题文字颜色和它的反色里取更醒目的那个。

### 6.1 文档外观和随主题外观

富文本控件有两种外观。默认是**文档外观**：不管主题和深浅模式，文字下面是白纸，"自动"颜色的字是黑色，像在 Word 里看文档；外框、焦点框、滚动条、标尺仍然跟着主题。**随主题外观**是把富文本当界面文字用：底、字、选区、链接都用主题的颜色(§6 的"主题"一段说的就是它)。

| 画什么 | 文档外观 | 随主题外观 |
|---|---|---|
| 文字区和内边距的底 | 纸，铺满外框里面(含内边距) | 主题的背景；文件有页面颜色或设了 `PaperColor` 时铺它 |
| "自动"颜色的字、表格的自动框线 | `--paper-ink`；控件自己的字体颜色(`Font.Color`，也就是 `DefAttributes.Color`；设在它自己或窗体以下的某个父控件上都算，`clDefault` 和 `clWindowText` 算没设)设了就用它。墨色和纸对比太弱时画成它的反色，所以深色的纸上字仍然看得清 | 主题的文字颜色(同样，设了字体颜色就用它) |
| 光标、拖列宽的竖线 | "自动"颜色的字落在纸上的颜色(深色页面颜色上也看得见) | 同左 |
| 输入法下划线 | 正在组的那些字自己的颜色 | 主题的 `TyRichEditComposition` |
| 选区 | `--paper-selection` | 主题的选区 |
| "自动"颜色的链接 | `--paper-link` | 主题的链接颜色 |
| 图片手柄 | 纸色填充 | 主题的 |
| 拼写提示的波浪线 | `--richedit-spelling` | 同左 |

| 属性 | 作用 |
|---|---|
| `ColorMode` | `rcmDefault`：这个控件自己不说，按主题层的 `--richedit-colors`，哪里都没写就是文档外观。`rcmDocument`：这个控件固定用文档外观。`rcmTheme`：固定随主题外观。 |
| `PaperColor` | 文字下面的底色，只影响显示，**不写进文件**。`clDefault`(默认)和 `clNone` 都是不设；系统色按设的那一刻的 RGB 写成令牌，之后不再跟着系统变。不设时：文档外观用主题的 `--paper`，随主题外观用主题背景。两种外观都起作用。文件自己的页面颜色(`DocumentColor`)优先于它：页面颜色是文档的内容，总是显示；`PaperColor` 只染没有页面颜色的文档，可以用来护眼。 |

两个属性都是控件自己 `StyleOverride` 里那个令牌的另一种写法(`ColorMode` 对应 `--richedit-colors`，`PaperColor` 对应 `--paper`)，所以窗体文件里存的只有 `StyleOverride` 一行；设成它正显示的值什么都不改。

**整个程序一起改。** 在控制器的 `StyleOverride` 里写：

```css
:root { --richedit-colors: theme; }
```

程序里所有没自己设 `ColorMode` 的富文本都随主题。同样，`:root { --paper: #F4ECD8; }` 给所有文档外观的富文本换一张纸；随主题外观只认控件自己 `StyleOverride` 里的 `--paper`，所以当界面文字用的那些不会被染。

**皮肤改纸上的颜色**，改这六个令牌，不用写部件的规则：

| 令牌 | 默认 | 作用 |
|---|---|---|
| `--richedit-colors` | `document` | 外观，`document` 或 `theme` |
| `--paper` | `#FFFFFF` | 纸色 |
| `--paper-ink` | `#000000` | "自动"颜色的字 |
| `--paper-selection` | `alpha(var(--accent), 0.30)` | 选区底色 |
| `--paper-link` | `#0563C1` | "自动"颜色的链接 |
| `--richedit-spelling` | `var(--danger)` | 拼写提示的波浪线(两种外观都用) |

`--richedit-colors` 写了 `document` 和 `theme` 以外的词时，这个词被忽略，由上一层(主题、控制器)决定，都没写就是文档外观。`--paper` 完全透明(alpha 0)等于没设：控件自己的就用主题层的，主题层的就用白色。

要用深色的纸(深色的 `--paper` 或 `PaperColor`)，同时把 `--paper-link` 也改成在深底上看得清的颜色：字、光标、框线会按对比自动换成浅色，链接色和选区不会。禁用时纸和字一起变淡，和外框一样。

## 7. 链接和书签

链接就是 Word 的 HYPERLINK 域，地址是 `'目标'`、`'#名字'`(本文档的书签)或 `'目标#名字'` 之一。用户这一层的方法：

- `InsertLink(地址, 文字)`：有选区时选区原样成为链接的文字；给了文字就用它替换；都没有就用地址本身作文字。地址在前，因为文字可以不给；构建器的 `Link(文字, 地址)` 按阅读顺序文字在前——在两者之间搬代码时留意参数顺序。
- `SetLink(地址, 文字)`：插入点或选区所在的链接换成新地址；给了文字，链接的文字也换掉。链接的其他设置保持原样：屏幕提示(`\o`)、目标框架(`\t`)和其他开关都不变。
- `RemoveLink`：链接不再是链接，文字留下，去掉链接的外观。
- `CanInsertLink`、`CanEditLink` 回答现在做不做得了；`LinkAtSelection` 给出链接的位置和地址。

它们是用户的操作：`ReadOnly` 时被拒绝，每个都是一步撤销，被拒绝时通过 `OnEditRefused` 告诉。链接的文字是域的结果，不能直接在里面打字，要用 `SetLink` 改。动作 `TTyRichEditInsertLink`(它的 `OnGetLink` 询问地址和文字；插入点在链接里时改的就是那个链接)和 `TTyRichEditRemoveLink` 从菜单做同样的事(见 §4)。

**两种外观。** `InsertLink` 给新链接 Word 的外观：下划线，文字没有自己的颜色时用 Word 的链接蓝，和 Word 新建的链接一样。构建器的 `Link` 做出来的是下划线加"自动"颜色，按主题的链接颜色画，会跟着皮肤变。两种情况下，文字有自己的颜色就保持那个颜色。

**书签。** `BookmarkCount`、`BookmarkName(下标)` 按书签位置的先后列出书签；隐藏书签(以"_"开头的名字，Word 给目录标题建的那种)要传 `AIncludeHidden` 才列出。`FindBookmark` 给出书签的起点和终点；`GoToBookmark` 把插入点放过去，并把那一行放到视图顶部(这是移动，不是修改，只读的页面也能用)。`AddBookmark(名字)` 标记选区或插入点所在的位置,`DeleteBookmark`、`RenameBookmark` 删除和改名；这三个和 `InsertLink` 一样是用户的操作，`CanEditBookmarks` 回答现在做不做得了。名字遵守 Word 的规则(`TyRichBookmarkNameValid`：字母开头，后面是字母、数字或"_"，最多 40 个)，比较时不分大小写。按需读入的大 RTF 文件里，找一个书签只读它两端所在的那几段。

**在书签处输入和粘贴。** 和 Word 一样，紧挨书签起点输入的文字进到书签里，紧挨书签终点输入的文字在书签后面；书签只是一个点时，文字在这个点后面。粘贴和输入法上屏的文字也是这样。粘贴、拖放或用 `InsertContent`、`AppendContent` 放进来的书签，如果文档里已经有同名的书签，就不放进来：文字照样进来，原来的书签不动。只带进来一端的书签也不放进来。剪切再粘贴，或者拖动移动文字，书签会跟着一起移过去。

**跟随链接。** 点击链接触发 `OnLinkClick(Sender, URL, Button)`，和 Delphi 一样。`'#名字'` 的链接接着会被跟过去：先触发 `OnFollowLink(Sender, Name, var Allow)`,`Allow := False` 就不跳；然后 `GoToBookmark`。书签不存在就什么都不做。`'目标#名字'` 和其他地址，控件从不自己跟过去。

**对象。** 点击或双击图片、或者显示图片的块(公式、嵌入对象)时，触发 `OnObjectClick`、`OnObjectDblClick`:`procedure(Sender: TObject; const AClick: TTyRichObjectClick; var AHandled: Boolean)`。这个记录里有对象(`RichObject`)、它的位置(`Pos`)、鼠标键、按键(`Shift`)、客户区像素的点(`Point`)和对象在客户区里的框(`Bounds`)；`PointInPicture(宽, 高)` 把这个点换算到那个大小的图片里——首页上的图片热区就这样做。用记录是为了以后加成员不会让已有的处理程序编译不过。`AHandled := True` 就不再做点击原本接着要做的事。`ObjectAtPoint(X, Y, Pos)` 找出某个点下面的对象。图片可以按它自己的大小交给 `TPicture` 或 `TBitmap`(`Picture.Assign(TheObject)`),`TTyRichPicture.SaveImageToStream` 写出它的文件字节。示例里看大图的窗体(`uviewerform.pas`)就是这样处理双击的。

## 8. 表格

表格可以用"插入 → 表格"做出来(`InsertTable(Rows, Cols)`，上限和 Word 一样：32767 行、63 列)，也可以从 Word、Excel 或另一个富文本控件粘贴过来、从文件读进来，或者在代码里搭(见下)。之后它的行列、尺寸和外观，用户可以用鼠标、键盘、§4 的动作来改，代码也走同样的门。示例的"表格"菜单、第二行工具栏上的边框下拉和底色按钮、右键菜单和"表格属性"窗体(`examples/classic/richedit/utableform.pas`)把这些都接上了；"示例文档 → 表格"打开一张用构建器搭的表(`utablesample.pas`)。

**选择。** 在一个单元格里，选区就是文字，和别处一样。选区盖到哪些单元格，按被选中的字符算，单元格的结束符(最后一段的段尾)也算这个格子的字符：从格首选到结束符之后，就是整格选中，整格高亮；停在结束符之前，选的是格子里的文字。两端落在同一张表的两个格子里，中间的格子是一个矩形(每一行取落在两个角格横向范围下的格子)；一端在表外，表内被盖到的行整行选中。Shift+方向键、Shift+单击、拖过格子的边，都会扩大这个矩形。用鼠标：

- 单元格左边缘内侧(指针变成指向右上的黑色小箭头)：单击选中这一格，拖动选多格；
- 表格左边的空白(指针变成指向右上的白箭头)：单击选中这一行，上下拖选多行(表格紧贴正文左边、左边空白太窄时，这个区域伸进第一格几个像素)；
- 第一行上方(向下的黑色小箭头)：单击选中这一列，左右拖选多列；
- 指针在表格上时，左上角出现一个小手柄，点它选中整张表。

代码里：`SelectCell`、`SelectRow`、`SelectColumn`、`SelectTable`(光标所在的格、行、列、表)；`SelectedCells` 给出范围(`TTyRichCellRange`：`InTable`、表的位置 `TablePos`、`Row0`、`Col0`、`Row1`、`Col1`、`WholeTable`、`LeftTwips`、`RightTwips`；行号是表格的行，碰到合并格时已经扩开；`Col0`、`Col1` 是格子序号，各按它所在那一端格子的那一行来数——有合并单元格的表里它们不是网格列，`LeftTwips` 到 `RightTwips` 才是这些格子横向的范围，可以拿它去 `TableGrid` 里找网格列)，`CaretCell(TablePos, Row, Col)` 给出光标所在的格。选择不算编辑：`ReadOnly` 时这些区域照样能选，只是没有手柄，什么也拖不动；`AllowSelection` 为 False 时没有这些区域，也没有手柄。动作 `TTyRichEditSelectCell`、`SelectRow`、`SelectColumn`、`SelectTable` 执行它们，由 `CanSelectCells` 决定是否可用。

**选中单元格时按键做什么。** Delete 清空它们，格子留着(一步)——代码里 `ClearCells` 做同样的事，`CanClearCells` 回答现在能不能做，动作 `TTyRichEditClearCells` 执行它；Backspace 删掉整个被选中的部分——整行选中删这些行，整列选中删这些列，整张表选中删表——其余同 Delete，只清空；剪切先复制这些格子，再做 Backspace 做的事(一块矩形复制后清空，整列复制后删列，整行和整张表按行剪切)；选区一头在表外时，打字、Delete、Backspace 和剪切都被拒绝；打字替换第一个格子的内容，其余格子不变(和 Word 一样)；字符格式、段落格式作用到每个选中的格子——每格整格都改，连最后一个字在内，没选中的格子一个也不碰，哪怕按阅读顺序它夹在选中的格子中间——一步撤销；选区一头在表外时，格式作用到屏幕上显示为选中的部分：表外选中的文字，加上选区碰到的那几行的每一个格子；加粗、字体框这些按钮显示的也是选中格子的状态，从第一个选中的格子读起。复制出来的是一张小表，外加用制表符分隔的文字，一行一行。光标在单元格里时粘贴一张表——控件自己的、Word 的、或者电子表格那种带制表符的文字——从这一格起逐格填进去，行不够在末尾加行，超出最后一列的丢掉，并说一次。没有自己字号的文字(控件的默认字号)复制、剪切、保存时都按它显示的字号写出，和它的字体按名字写出一样：粘贴回本控件或者字号不同的另一个控件，不论是单元格还是文字，都和原来一样大；文字自己的字号、字体、颜色原样带过去。

**按选区增删行列。** "在上方 / 下方插入行"和"在左侧 / 右侧插入列"按选中的格子盖到几行(几列)就插几行(几列)——选了三行就插三行——插在第一行上方或最后一行下方(第一列左侧或最后一列右侧)；没选格子时在光标处插一行(一列)。"删除行""删除列"删掉选区盖到的行(列)，按选区画出来的样子算(盖满所有列的矩形就是整张表)；"删除表格"删整张表。每个都是一步撤销。

**在表格前按回车。** 文档以表格开头时，表格前面没有段落可放插入点。插入点在它第一个格子的最开头(没有选区，格子里有没有字都一样)时按 Enter，会在表格前面加一个空段落、插入点进到里面，和 Word 一样，一步撤销；其他地方按 Enter 仍是在格子里分段，只读时什么也不做。

**尺寸。** 指针移到列的边线上变成 ↔：拖动移动这条边线；拖动时只有一条参考线跟着指针，松手才应用，一步撤销。默认两侧的格子此消彼长，表宽不变；按住 Shift 只改左边那一格，右边的整体跟着边线移动，表宽随之变。表格最右边的边线改最后一列和表宽；最左边的边线移动表格的起点，第一列跟着变。选中了单元格时只改这些行(和 Word 一样)，否则改有这条边线的每一行(相距 15 缇以内的边线算同一条)。一个格子不会窄于它的内边距加文档字体的一个平均字宽(字号的一半)，参考线到这里就停。双击列的边线，左边那一列的宽度变成它各格最长一行的宽度加内边距(不超过正文宽度)：格里的每一段排成一行(强制换行才另起一行，缩进和制表符算在内)，取最宽的那一行，这样没有哪一格会折行；选中了单元格时只量、也只改这些行(和 Word 一样)。指针移到行的下边线上，或者线下紧挨着的几个像素(线上方是这一行的文字，不算)，变成 ↕：拖动把这一行——选中的那些行——设成"至少这么高"，不会矮于内容。拖动中按 Esc，或者松手时什么也没动，什么都不变。光标在表格里时，标尺(§3)上显示光标所在行的列边界，也可以在标尺上拖。

对应的成员：`SetColumnWidth(Twips)`(选中的列，没选就是光标所在的列，右边的列跟着平移，和 Word 的"表格属性"一样)、`SetRowHeight(Twips, Exact)`(光标所在的行、选中的行；0 且不固定：跟内容一样高)、`AutoFitColumn`(选中的列，没选就是光标所在的列)、`DistributeColumns`(每行的格子一样宽)、`DistributeRows`(各行设成平均高度，"至少")、`FitTableToWindow`(表格和正文一样宽)；`CanResizeColumns`、`CanResizeRows` 说它们现在能不能执行。自己做标尺用 `CaretRowEdges` 和 `MoveCaretRowEdge`。

**单元格格式。** 都作用在选中的格子上(选区两端在同一张表里)，否则作用在光标所在的格子上，各是一步撤销：`SetCellShading(Color)`(`clNone`：无底色)、`SetCellBorders(Preset, Border)`、`SetCellPadding(Left, Top, Right, Bottom)`(单位缇；-1 表示这一边不变)、`SetCellVAlign(rcvTop / rcvCenter / rcvBottom)`，以及整张表的 `SetTableAlign(Align)`(缩进不变)或 `SetTableAlign(Align, IndentTwips)`；`CanFormatCells` 说它们现在能不能执行。`GetTableProperties` 给出选区的行高和规则、光标所在列的列宽、表格的对齐和缩进、内边距、垂直对齐、底色和框线(`Lines`：外框的左、上、右、下四边和内部的横线、竖线,`rclLeft` … `rclInsideV`),`Uniform` 列出整个选区里一样的字段;`ApplyTableProperties` 把 `Changed` 列出的字段一起设好，一步撤销——"表格属性"窗体调的就是它。边框(`TyRichBorder(Style, WidthTwips, Color)`)由线型——`rbsNone`、`rbsSingle`、`rbsDouble`、`rbsDotted`、`rbsDashed`;文件里别的线型读成 `rbsOther`,按单实线画、原样写回——宽度(缇，Word 的 ½ 磅是 10)和颜色(`clDefault`：自动，取画在那里的文字颜色；表格内部有底色的格子上取和底色对比的颜色，表格外框和"自动"颜色的字同色：文档外观里是纸上的墨色，随主题外观里是主题的文字颜色)组成。各预设设的线：

| 预设 | 设哪些线 |
|---|---|
| `rbpAll`、`rbpNone` | 每个选中格子的每一边(`rbpNone`：没有线) |
| `rbpOutside` | 选中矩形的外框 |
| `rbpInside` | 选中格子之间的线 |
| `rbpInsideH`、`rbpInsideV` | 选中各行之间 / 各列之间的线 |
| `rbpTop`、`rbpBottom`、`rbpLeft`、`rbpRight` | 矩形的那一条边 |

**一条线，一个定义。** 两个单元格共用的一条线，在文件里写了两遍：一个单元格的这一边，和另一个单元格对着它的那一边。Word 让这两处保持一致，只显示一条线；控件写出的每条线也是这样。通过 `SetCellBorders`(每种预设都算，"无"也算)或构建器的 `CellBorders` 给单元格某一边设边框时，旁边那个单元格对着的一边也在同一步撤销里设上(上下相邻的行里，是整条边都落在设了边框的单元格下面的那些单元格；只有一部分落在下面的，保留自己的);插入、删除行列之后，两边也还是一致的。只有别的程序做的文件会给一条线两个定义：这时控件画两者中较宽的那个(一样宽时画右边或下边那个单元格的),这也是控件显示的线可能和 Word 不同的唯一情况。

**在代码里搭。** 构建器的表格成员(§5)：`Table(widths)`——各列宽度，单位缇，空数组表示正文宽度内等分——打开第一行；`Row(height, exact)` 开下一行，跟内容一样高(0)、至少或正好这么多缇高；每个格子的内容前调 `Cell`，跨几列几行的格子用 `Cell(colSpan, rowSpan)`——被跨格盖住的位置由构建器自己补上，不要为上面跨下来的位置调 `Cell`，做出来的表和 `MergeCells` 合并出来的一样(文件相同)；在格子里，`Shading(color)` 是格子的底色，`CellBorders(sides, style, width, color)` 是这几边的线，`CellPadding(left, top, right, bottom)` 是内边距(缇；负数会抛异常；没设的格子取行的)，`CellVAlign` 是内容的垂直位置；`TableAlign(align)` 或 `TableAlign(align, indent)` 是表格的对齐和起点；`EndTable` 结束表格。每一行的格子加上被盖住的位置必须填满表格的列。示例"示例文档 → 表格"里那张价目表，原样摘自 `examples/classic/richedit/utablesample.pas`：

```pascal
procedure AddPriceTable(B: TTyRichBuilder);
const
  Outline = 30;                         // 1½ pt, in twips; the lines inside stay ½ pt
  Shade = TColor($00F7EBDD);            // a light blue ($BBGGRR)
var
  r, c: Integer;
  cells: array[0..4, 0..3] of string;

  // the open cell's sides on the table's edge get the thicker line
  procedure Edge(ARow, ACol: Integer);
  var
    sides: TTyRowCellSides;
  begin
    sides := [];
    if ARow = 0 then Include(sides, rcsTop);
    if ARow = 4 then Include(sides, rcsBottom);
    if ACol = 0 then Include(sides, rcsLeft);
    if ACol = 3 then Include(sides, rcsRight);
    if sides <> [] then B.CellBorders(sides, rbsSingle, Outline);
  end;

begin
  cells[0, 0] := rsTsItem;   cells[0, 1] := rsTsCount; cells[0, 2] := rsTsPrice; cells[0, 3] := rsTsAmount;
  cells[1, 0] := rsTsPencil; cells[1, 1] := '12';      cells[1, 2] := '1.50';    cells[1, 3] := '18.00';
  cells[2, 0] := rsTsEraser; cells[2, 1] := '5';       cells[2, 2] := '2.00';    cells[2, 3] := '10.00';
  cells[3, 0] := rsTsNotes;  cells[3, 1] := '3';       cells[3, 2] := '8.50';    cells[3, 3] := '25.50';
  cells[4, 0] := rsTsTotal;  cells[4, 1] := '';        cells[4, 2] := '';        cells[4, 3] := '53.50';
  B.Table([2400, 1300, 1500, 1800]).TableAlign(rraCenter);
  for r := 0 to 4 do
  begin
    if r = 4 then B.Row(480, True)      // exactly 480 twips (24 points) high
    else if r > 0 then B.Row;
    for c := 0 to 3 do
    begin
      B.Cell;
      Edge(r, c);
      if r = 0 then B.Shading(Shade).Bold;
      if r = 4 then B.CellVAlign(rcvCenter).Bold;
      if c > 0 then B.Align(paraRight);
      B.Text(cells[r, c]).Reset;
    end;
  end;
  B.EndTable;
end;
```

**合并单元格。** 表格是一张网格：它的列是所有格子边线的并集，一个格子占一列或几列、一行或几行。Word 把横向合并的格子写成一个宽格子，纵向合并的写成合并标记；这两种，加上横向合并的老标记，都读成同一张网格，`TableGrid(TablePos)` 给出它(用到时把表的各行走一遍现做；调用方负责释放)。相差几缇的边线算一条：一条边线只要离它那一组的第一条不超过 15 缇就归这一组(正好 15 缇算同一条，16 缇就是另一条)，组和组不会连成一串。标着接续上方合并的格子，只有左右边线和上面那格一致时才算被盖住；宽度不同的，或者上面根本没有可接续的，就是一个独立的格子，和 Word 显示的一样。`TyRichCellVMerge`、`TyRichCellHMerge` 给出格子的合并标记(`rcmNone`、`rcmFirst`、`rcmContinue`)；`TyRichCellContinuesAbove(RowAbove, Row, Cell)` 不建网格，按这条规则回答一个格子是不是接续它上面的格子。纵向合并里接续的空格子是被盖住的：它不显示内容，Tab 和 Shift+Tab 跳过它，左右方向键越过它，上下方向键按位置穿过合并区(从合并区往下到它下面那一行)，在合并区里任何地方点击都落到它的格子里。纵向合并的格子把内容排在它占的所有行里，按它的垂直对齐放；每一行的高度由这一行自己的格子决定，合并格放不下时，它的最后一行长高(和 Word 一样；固定行高的行不长，内容在底边截掉)。单元格选区碰到合并格时会扩到把它整个包进来，所以格式、复制和 Delete 都按整个合并格来：高亮的是什么，操作拿的就是什么。插入点在合并格里时，它代表整个格子，和选中这个格子一样：格式(底色、边线、内边距、对齐)给到它每一行里的那一格；`InsertRow` 在它最后一行下面或第一行上面插入它所占的那么多行，`InsertColumn` 在它外侧边线处插入它所占的那么多列；`DeleteRow`、`DeleteColumn` 删掉它占的每一行、每一列。对合并区横穿的一行用 `SelectRow`，高亮的是扩开后的那几行，Backspace、剪切和 `DeleteRow` 删的也是这几行。

`MergeCells` 合并选中的单元格(同一张表里至少两格，而且要成矩形：它覆盖的每一行，格子都要正好在它的左右边线上起止——Word 里各行不齐的表不一定满足)：左上格按阅读顺序接上其他格子的段落——空格子不添东西——保留自己的底色、内边距和对齐，保留矩形外沿原来的边线；横向合并成一个宽格子，纵向用合并标记(Word 自己的写法)。`SplitCell(Columns, Rows)` 拆分光标所在的格子：合并过的格子拆成它占的那么多列时还原网格本来的列，其他列数按宽度平分；跨几行的格子，`Rows` 必须能整除行数；一行里的格子拆成几行会在它下面加行，这一行的其他格子向下盖过新行。内容留在第一个格子里。每次都是一步撤销；`CanMergeCells`、`CanSplitCell` 回答现在能不能做(整个选中一个格子，不管合并过没有，都没什么可合并)，动作 `TTyRichEditMergeCells`、`TTyRichEditSplitCell` 执行它们。两者的每一种拒绝都通过 `OnEditRefused` 用各自的话说明：选的不是同一张表里的格子、格子不成矩形、表格里套着表格、数字小于 1 或者是 1 × 1、行数不能整除格子所跨的行数、一行超过 63 个格子(`CRichMaxTableCols`)、表格超过最多行数(`CRichMaxTableRows`；两者都在 `tyControls.RichEdit.Model` 里)。拆分动作先触发 `OnChooseSize(Sender, CellColumns, CellRows, var Columns, var Rows, var Split)`：先是格子占的网格列数和行数(动作执行时读一次)，然后是要拆成的数——格子合并过时预先填成它占的(Word 的做法)，否则填动作的 `Columns` × `Rows`；列在前，和 `SplitCell` 的参数顺序一样。`CaretCellSpan` 把同样的数给应用程序自己的对话框。拆成几行的格子，各部分之间只有一条线，就是它原来的上边线；最后一部分保留原来的下边线。保存时没被改动的行照旧是原来的字节。

**含合并单元格的表的行和列。** 合并单元格不再挡行列的增删(只有嵌套表格才挡)：在纵向合并区里插一行，合并区多一行；从里面删一行，少一行；删掉合并区的第一行时，内容移到接下来那一行，由它开始合并区；只剩一格的合并区变回普通格子。在被合并格子横跨的边线处插一列，那个格子变宽；删列时完全落在其中的格子删掉，伸出去的合并格子保留内容、变窄。最后一格按 Tab、对整行整列按 Backspace 和剪切，都和普通表格一样。不是规整网格的表——有合并单元格，或者各行格子数不同(Word 常这样)——这些操作都按网格做。列宽(`SetColumnWidth`、`AutoFitColumn`、双击边线、拖动边线)在有这条边线的每一行里移动同样的距离，往左不超过这些行里边线左边那一格允许的程度(适应内容时也不小于它的内容)，所以表格的右边缘保持齐平；插入点在横向合并的格子里时，差额落在它所占的最后一个网格列上。没有哪个操作能让表格宽过 Word 的 22 英寸(31,680 缇，`CRichMaxTableTwips`)：拖动和设列宽到这里就停，会让表格超出的插入列会被拒绝，并通过 `OnEditRefused` 说明(“表格最宽 22 英寸”)；不论后面的列跟不跟着动，拖动边线都不会让有这条边线的任何一行里的格子窄过它的最小宽度(内边距加一个字符)。`DistributeColumns` 也按网格做：选区下(没选就是全部)的网格列变成一样宽，每个格子仍占它原来的那几列。复制单元格时保留合并(复制出来的是按网格列排的表，合并照旧；它的文本每行的制表符分隔字段数等于网格列数，合并格的文字放在它的第一个位置)，粘贴进单元格按网格填：一行一行，被粘贴的每一格依次进入从选区左边起下一个没被合并盖住的格子。控件写出的行里，每个格子的 Word 首选宽度都是它自己的宽度，Word 打开时的版式和这里一样。

**用代码搭合并的单元格。** 构建器的 `Cell(ColSpan, RowSpan)` 从这里打开一个跨这么多列、这么多行的格子；它在下面几行盖住的位置不用再调 `Cell`，构建器会跳过。跨格的边框、内边距、底色和对齐只在打开它的那个格子上给一次。示例"示例文档 → 表格"里的第二张表，原样摘自 `examples/classic/richedit/utablesample.pas`——表头一格跨三列，左边一格跨两行：

```pascal
procedure AddMergedTable(B: TTyRichBuilder);
const
  Shade = TColor($00F7EBDD);            // the price table's light blue
begin
  B.Table([1700, 2000, 2000, 2000]).TableAlign(rraCenter);
  // the first row: a cell, then one cell over the other three columns
  B.Cell.Shading(Shade).Bold.Text(rsTsTime).Reset;
  B.Cell(3).Shading(Shade).Bold.Align(paraCenter).Text(rsTsDays).Reset;
  // "Morning" covers this row and the next; the next row's Cell calls skip its place
  B.Row.Cell(1, 2).CellVAlign(rcvCenter).Text(rsTsMorning);
  B.Cell.Text(rsTsReading).Cell.Text(rsTsWriting).Cell.Text(rsTsDrawing);
  B.Row.Cell.Text(rsTsMusic).Cell.Text(rsTsSport).Cell.Text(rsTsScience);
  B.Row.Cell.Text(rsTsAfternoon).Cell(3).Align(paraCenter).Text(rsTsFree);
  B.EndTable;
end;
```

示例里，"表格 → 合并单元格"合并选中的格子，"表格 → 拆分单元格..."用一个小窗体问列数和行数(`usplitform.pas`)：动作让普通格子从 2 × 1 开始，合并过的格子从它跨的列数和行数开始，直接点确定就拆回原样；这两项在表格的右键菜单和第二行工具栏上也有。

**什么会被拒绝，为什么。** 每次拒绝都通过 `OnEditRefused` 说一次，不抛异常，什么都不改。

- 含嵌套表格的那一行：嵌套表只以文件里的字节保存，所以这一行的外观、宽度、高度不能改。作用在多行上的格式、尺寸、平均分布行高会改其余的行、留下这一行，并说一声；平均分布各列和增删行列整张表都拒绝。
- 按需读入的大 RTF 文件里大到没法整张读进来的表(文件里约 1 MB 以上)：要看整张表的操作——改列宽、增删列、表格对齐、选中整列或整张表——被拒绝；已读入部分的格子和行可以选、可以改格式。
- 纯文本文档没有可编辑的表格；只读或禁用的控件什么都不做，也什么都不说。

**大表格上的开销。** 在 10,000 行的表里，改一个格子的格式、一行的行高、在最后一格按 Tab，都在一次按键的时间内；改一列在全部 10,000 行里的宽度约 130 毫秒；选中一列只高亮屏幕上看得到的行；合并单元格只涉及它们所在的那几行(几毫秒)，拆分要把表的网格读一遍(约 35 毫秒)；在合并区里按键不读网格。`DistributeRows` 要把每一行排版一遍来量高度，是同步的：10,000 行、每行三格约半秒(性能套件里到画完为 460 至 500 毫秒)，期间显示等待光标。

## 9. 文件

- **RTF**：读，写。没改过的文档保存出来和原文件逐字节一样；改过的，没改的部分原样写回。控件不认识的内容挂在它所在的段落、文字或一个对象上保留，保存时原样写回。中文：读的时候按字体的 `\fcharset` 解码，没有就按 `\ansicpgN`；双字节的 `\'xx\'xx` 拼成一个字；`\uN` 和 `\ucN` 都认。写的时候每个非 ASCII 字符写成 `\uN` 加后备字节，中文字体写 `\fcharset134`。大的 RTF 文件是按需解析的：先建索引，用到哪段才解析哪段。
- **列表**:写成 Word 的列表表(`\listtable`、`\listoverridetable`,段落上 `\lsN\ilvlM`),旁边留一份 `{\*\pn …}` 给系统的 RichEdit 这类不认列表表的程序;Word 里显示的编号和控件画的一样。规则只有一条：给了起始号的项从这个号开始一个新列表(构建器的 `Numbered(0, 5)`),没给的(`Numbered`,起始号 0)接着同一级的前一项编;遇到更外层的项、不是列表项的段落或同一级换了种类，列表就断开，下一项从 1 开始。所以 `Numbered(0, 5)`、`Numbered`、`Numbered` 是 5、6、7,紧接着的 `Numbered(0, 1)` 又是 1;内层的项跟在外层的项后面总是从 1 开始。级别是 0 到 8(RTF 和 Word 只有九级)。
- **纯文本**：编码先看 BOM，再看是不是合法的 UTF-8，最后用系统的 ANSI 代码页(`TextEncoding`、`TextCodePage` 可以指定)。保存时保持原来的编码、BOM 和换行符。
- **自动选格式** 载入时，代码或对象检查器显式设置的 `PlainText := True` 优先。否则先检查 RTF 签名，再问注册的处理器，最后按文本读。保存时，显式设置的纯文本优先。点名打开后存回原文件会沿用指定格式。另存时先看 `.rtf` 和 `.txt`，再查可写的注册扩展名，最后看文档的纯文本状态。
- **图片**按原来的字节保存(PNG、JPEG)；写字板存的图片(一个只装着一张位图的 WMF)也能画出来，画不了的图元文件显示成一个框，字节照样保留。表格、合并单元格、表格里的表格都能读、显示、原样存回；含嵌套表格的表格不能增删行列。

### 9.1 自己加文件格式

RichEdit 示例可以打开、编辑和保存 Markdown（`.md`、`.markdown`）及 HTML（`.html`、`.htm`）。在“文件 → 示例文档”里有两份茶会准备清单，打开后可编辑，首次保存会让你选文件名。用“文件 → 打开”载入自己的文件后，Ctrl+S 沿用打开时的格式。在“另存为”中直接输入已知扩展名即可转换格式，也可以主动选择文件类型来指定格式。

想让程序打开 Markdown，把 [umarkdown.pas](../../examples/classic/richedit/umarkdown.pas) 所在目录加到工程的搜索路径，在 `uses` 里引用 `umarkdown` 和 `tyControls.RichEdit.Formats`。参照 `umain.pas` 在初始化时注册处理器，退出时注销。组件包本身只内置 RTF 和文本。

```pascal
Editor.LoadFromFile('notes.md');
Editor.LoadFromFile('notes.txt', 'markdown');
Editor.SaveToFile(Editor.SourceFile);
Editor.LoadFromStream(Input, 'markdown');
Editor.SaveToStream(Output, 'text');
Editor.LoadFromFile('tea.htm');
Editor.SaveToFile('tea.md', 'markdown');
Editor.SaveToFile('tea.html', 'html');
```

用 `ExportToFile(Path, 'markdown')` 导出副本时，格式处理器可以取得目标路径，用来保存旁边的图片。导出会保留 `SourceFile`、`SourceFormatName`、`Modified` 和撤销历史的保存点。`ExportToFile` 和按格式名调用的 `SaveToFile` 都可以传入第三个参数 `TTyRichFileCheck`。临时文件写完并刷新后，控件会在替换目标文件前调用它。回调抛出异常可取消替换。TyWordpad 用这个接口检查其他程序是否改动了文件。

第二行把扩展名为 `.txt` 的文件交给 Markdown 处理器。第三行存回原文件，仍用 Markdown。四个读写方法都接受格式名，内置名称是 `'rtf'`、`'text'`。格式名传空串等于自动识别，和不带格式名的重载一样。在接受枚举值的重载里传 `rfCustom` 会抛出 `ETyRichEdit`，应改为传格式名。名字不分大小写，未注册或读写方向不支持时抛出 `ETyRichEdit`。可以用 `TyFindRichFormat` 查已注册的应用格式。载入成功后看 `SourceFormatName`，自定义格式的 `SourceFormat` 是 `rfCustom`。用名字指定格式时无需传这个枚举值。

**注册与识别**

在 `tyControls.RichEdit.Formats` 中找到 `TTyRichFormatHandler`。为程序自己的格式派生一个类。示例的声明如下。

```pascal
  TMarkdownFormat = class(TTyRichFormatHandler)
  public
    class function Name: string; override;
    class function DisplayName: string; override;
    class function Extensions: string; override;
    procedure Load(AStream: TStream; ABuilder: TTyRichBuilder;
      AContext: TTyRichFormatContext); override;
    procedure Save(ASource: TTyRichContent; AStream: TStream;
      AContext: TTyRichFormatContext); override;
  end;
```

`Name` 是稳定的名字，`DisplayName` 显示在对话框里，`Extensions` 给出 `.md;.markdown` 这样的列表。只读格式覆盖 `CanSave` 返回 False，只写格式相应覆盖 `CanLoad`。调用 `TyRegisterRichFormat(TMarkdownFormat)` 注册，同名时后注册的类生效。同一个类再注册一次不会有任何变化，位置也不变。名字为空、`'rtf'` 或 `'text'` 时抛出 `ETyRichEdit`。扩展名漏写点号（`'md'`）时按 `.md` 处理。注销用 `TyUnregisterRichFormat(TMarkdownFormat)`。注册表由整个程序共享，每次读写都通过类引用创建新的处理器实例。处理器的字段需要初始化时，覆盖虚构造函数 `Create`。

大多数格式保存时都会丢掉一些东西：Markdown 没有颜色，纯文本没有格式。`Lossless` 说明处理器能否保留控件里的全部内容，不覆盖时为 False。`TyRichFormatLossless(AName)` 按格式名回答：`'rtf'` 为 True，`'text'` 和未知的名字为 False，其余由处理器自己回答。程序在用别的格式覆盖文档本身的文件之前可以先问它，TyWordpad 的"可能丢失格式"提问就是这样做的。

自动识别时，控件把当前位置起最多 4 KB 的字节和文件名传给 `Sniff`。后注册的先问。`rsnYes` 表示能确定，优先于任何扩展名匹配。`rsnMaybe` 只有扩展名也匹配时才有效。`rsnNo` 排除这个处理器。没有文件名的流需要明确的签名或调用方点名。给单个控件设 `CustomFormats := False` 可以关掉自动识别，点名仍然有效。

示例使用 `TyRichFormatFilter(False)` 和 `TyRichFormatFilter(True)` 生成打开、另存为的过滤器。把从 1 开始的 `FilterIndex` 传给 `TyRichFormatOfFilterIndex`。返回空串时调用不带名字的方法，其余情况按返回的名字打开或保存。这样选择“所有文件”可以自动识别，选择 Markdown 就能按 Markdown 读 .txt 文件。

**读进来**

`Load` 接收流、`TTyRichBuilder` 和 `TTyRichFormatContext`。示例用 `AContext.ReadAllText(AStream)` 处理 BOM、UTF-8 和本地编码，再逐行分析。遇到标题时按级别设定字号、粗体和段间距。连续两个空格结尾或反斜杠结尾写成段内换行 `Text(#10)`。构建器的常用扩展有以下几项。

| 方法 | 用途 |
|---|---|
| `PictureBytes(Data, WidthPt, HeightPt)` | 保留 PNG、JPEG 原始字节，显示尺寸用点 |
| `PictureBytes(Data, rpfEmf, WidthPt, HeightPt)` | 原样保留 BMP、DIB、EMF、WMF 的字节，不解码，控件只能显示成占位框的图元文件也一样 |
| `Numbered(lkUpperRoman, 0, 4)` | 顶层从 IV 开始，也可选大小写字母、大小写罗马数字和十进制 |
| `LineSpacingAtLeast(14)`、`RightToLeft` | 最小行距为 14 点，记录段落方向。方向标记不提供完整的双向排版 |
| `DefaultFont('Cambria', 11)`、`PageSetup(11906, 16838, 1440, 1440)` | 设默认字体、纸宽、纸高、左右边距，页面单位为缇。只有替换全文时才改文档设置 |

读入是同步的。构建器从清空后的文档默认值开始（控件字体、默认页面），与之前打开过什么文档无关。处理器只写构建器，正常返回后控件才替换内容，清空撤销并清除 `Modified`。出错直接抛异常，之前的文档和撤销记录仍在。`AContext.Progress(Done, Total)` 转发给 `OnLoadProgress` 或 `OnSaveProgress`，返回 False 时用 `Abort` 退出。控件会接住载入取消的 `EAbort`。大文件的按需解析和未改内容逐字节写回属于内置格式。

**写出去和遍历选区**

从 `tyControls.RichEdit.Visitor` 的 `TTyRichVisitor` 派生，只覆盖需要的回调。下面是 Markdown 示例的保存方法。如果遍历时出错或取消，它会尝试清理本次新建且未被改动的图片。

```pascal
procedure TMarkdownFormat.Save(ASource: TTyRichContent; AStream: TStream;
  AContext: TTyRichFormatContext);
var
  writer: TMarkdownWriter;
  i: Integer;
begin
  writer := TMarkdownWriter.Create;
  try
    writer.FOutput := AStream;
    writer.FFileName := AContext.FileName;
    writer.FNewImages := TStringList.Create;
    writer.FNewImages.OwnsObjects := True;
    try
      ASource.Walk(writer);
      if AContext.Cancelled then Abort;
    except
      for i := 0 to writer.FNewImages.Count - 1 do
        if writer.FNewImages.Objects[i] <> nil then
          TImageData(writer.FNewImages.Objects[i]).Rollback(writer.FNewImages[i]);
      raise;
    end;
  finally
    writer.FNewImages.Free;
    writer.Free;
  end;
end;
```

`BeginParagraph` 能拿到缩进、行距、列表层级、已经算好的 `ListNumber` 和 `ListMarker`。`ListMarker` 是控件正显示的编号：控件显示文件自带的编号时就是它，编辑让列表重新编号以后是算出来的编号（保存后也不会变回文件里的旧编号）。`Text` 每次给出一段同格式文字，另有段内换行、图片、链接和书签回调。访问者按表、行、单元格、段落的顺序进入表格，合并格只回调一次。字号及段落尺寸用点，表格尺寸用缇。图片可以用 `SaveToStream` 复制原字节。访问时不能修改文档，也不要把图片视图留到回调结束后使用。

```pascal
Editor.WalkContent(Visitor);
Editor.WalkContent(Editor.SelStart, Editor.SelLength, Visitor);
```

范围沿用选区的起点和字符数。碰到半个链接或单元格，按完整链接或格子给出。可以把 `TTyRichBuilderVisitor.Create(Builder)` 交给 `WalkContent`，再把构建器交给另一个控件的 `SetContent`。测试对比了用构建器搭出的综合示例往返前后的 RTF 字节。图片按原始字节复制，什么格式都一样。构建器可以通过 `Hidden(True)` 保留隐藏文字。访问者能读取文字保护和基线偏移，构建器目前会忽略这两种属性。链接内的多种文字样式也会合成一种。

自定义格式存文件时先写同目录临时文件，成功后替换目标，记录来源并清除 `Modified`。不指定格式调用 `SaveToFile(Editor.SourceFile)` 时，沿用载入这个文件的处理器，不管当初是怎么选中它的：靠签名、靠 `.txt` 这类内置格式也认的扩展名，或者载入后又关掉了 `CustomFormats`。如果最后一步替换失败时原文件已经不在了，新内容不会被删掉：临时文件保留下来，异常信息里写明它的路径。写到流不会改变来源和修改状态。把富文档存成纯文本仍算导出。

**HTML 示例的读写范围**

示例注册了 [THTMLFormat](../../examples/classic/richedit/uhtmlformat.pas)。读取时用 Free Pascal 自带的 HTML 解析器，支持常用段落和行内格式、标题、链接、列表、合并表格、单元格底色及四边的线型、宽度和颜色。相邻单元格共用一条边。样式取自标签和行内 CSS。图片可用内嵌 PNG、JPEG 或文档目录下的相对路径。示例不执行脚本、不下载远程图片，无法载入的图会保留替代文字。

[写出器](../../examples/classic/richedit/uhtmlwrite.pas) 生成独立的 UTF-8 HTML 文件，把 PNG 和 JPEG 嵌入文档。保存会重建标记，原网页的样式表、脚本、复杂布局等不会保留。编辑网页原件时建议先另存副本。

**Markdown 样板的取舍**

示例支持标题、粗斜体、删除线、行内及围栏代码、链接、图片、分级列表、引用和 GFM 表格。写出时用约定的字号和粗体识别标题，用等宽字体和底色识别代码。表格会丢掉合并关系。图片只从文档所在目录及其子目录按相对路径读取，缺图保留文字。存文件时在旁边生成图片文件，存到流时写出 `[image]` 占位文字。 如果处理器返回后替换主文件失败，已写出的图片会保留。样板会规范化写法，不能保证任意 Markdown 原样往返。

模型没有独立的页眉页脚、分节、脚注、批注、形状或公式接口。嵌套表格以外层格子中的段落呈现，格子带 `HoldsNestedTable` 标记。链接以外的域等保留对象由 `Opaque` 给出可显示的文字，处理器可选择采用或略过。注册文件格式不会接管剪贴板和拖放格式。

## 10. 大文件

承诺的：100 MB 的 txt 和 100 MB 的 RTF 能打开、能编辑而不卡——第一屏 1 秒内出来，滚到任意位置 100 毫秒内，敲一个键 30 毫秒内，内存不超过文件大小的 3 倍。界面线程上唯一跟文档大小成正比的事是载入时的那一遍扫描；其他的事只碰看得见的部分，或者在后台分片做，可以取消(`OnLoadProgress`、`CancelLoad`、`FindNextAsync`、`ReplaceAllAsync`、`CancelFind`)。

本机性能测试(`TTyRichEditPerfTest`)的数字：

| 测的是什么 | 时间 |
|---|---|
| 100 MB 的 txt：载入并画出第一屏(文件刚写过，在系统缓存里) | 338 毫秒 |
| 100 MB 的 txt：跳到中间并画出来 | 52 毫秒 |
| 100 MB 的 txt：在中间敲一个字，到画完 | 2.1 毫秒 |
| 100 MB 的 RTF：载入第一片并画出第一屏 | 330 毫秒 |
| 100 MB 的 RTF：其余部分在后台建完索引(不卡界面) | 1.5 秒 |
| 100 MB 的 RTF：在中间敲一个字，到画完 | 1.6 毫秒 |
| 载入 100 MB 后进程的峰值内存 | 约 180 MB |
| 10,000 行的表格里按 Tab | 1.1 毫秒 |
| 全选 100 MB 的 txt / RTF 后，23 个动作的第一轮更新(问控件的那一次) | 50 / 70 毫秒 |
| 之后的一轮空闲更新 | 0.0 毫秒 |
| 移动 50 M 个字符的选区(拖放) | 314 毫秒 |
| 粘贴 10 MB 的 RTF | 3.6 秒 |

(Windows 10，测时机器的负载 3% 到 5%。)

想在自己的机器上核对这些承诺，测试旁边有一个工具：`tools/richedit-bench` 会生成那几份 100 MB 的文件(UTF-8 和 GBK 的文本、带格式和列表表格的 RTF、200 张图的 RTF、20 万个链接的 RTF、2,000 个公式的 RTF)，每个数字各在单独的进程里量五次，取中位数和承诺的线对照着打印出来；开关见它的 README。在上面这台机器上、按控件现在的样子，94 个数字没有一个超线：第一屏 270 到 563 毫秒(最慢的是 GBK 文本，边读边转码)，到任意位置最多 73 毫秒，敲一个键最多 2.3 毫秒，内存峰值对文本和 RTF 是文件的 2.0 到 2.5 倍，对那份带图的 RTF 是 1.5 倍。

慢的地方，也就是跟改动范围成正比的事：

- 对整篇文档的格式写(全选后设粗体)：命令要碰每一段，按需解析的 RTF 会被全部解析一遍；范围大时显示等待光标。
- 全选后复制、剪切，或者粘贴一大段：跟内容大小成正比。
- 同步的 `FindText`、`FindNext`、`ReplaceAll` 一直找到底；长文档用 `FindNextAsync`、`ReplaceAllAsync`，它们在后台分片跑。
- 保存一个改过的大文件要把整篇写出去。

## 11. 和 Delphi 的 TRichEdit、RichMemo 不一样的地方

完整的列表在 [LCL 差异](../lcl-differences.md)的最后一节。概括一下：

- 不是 Windows 的 RichEdit：没有 `EM_` 消息，`Perform(EM_…)` 不起作用，那一页列了每个消息该用什么代替；
- 位置是码点，不是 UTF-16 单元；
- `ReadOnly` 只挡用户，程序的写照样能改；用户的操作(`CutToClipboard`、`Undo` ……)在只读时什么都不做，和 Delphi 一样；
- `PlainText` 是文档的状态，载入文本文件会把它设成 `True`；
- 保护区域的写入会被拒绝，`OnEditRefused` 会报告原因。`OnProtectChange` 可以逐次放行，第二、三个参数是起点和长度，不是 Delphi 的起点和终点(§2.1)。剪贴板在操作时立即写入，可通过 `OnCopy`、`OnCut`、`OnPaste` 接管操作，迁移时无需处理延迟写入的 `OnSaveClipboard`。`OnResizeRequest` 换成 `OnContentSizeChange` 加 `ContentHeight`（§6）。
- RichMemo 的 `Search` 向后找的规则照 RichMemo 的后端来；`ZoomFactor` 是 `Zoom / 100`。

## 12. 扩展点

- **事件**：`OnEditRefused`(用户的操作被拒绝，原因是一句可以给用户看的话)、`OnObjectResize`(用手柄改图片大小之前，可以改或取消)、`OnDropFiles`(拖进来的文件，自己处理还是交给控件)、`OnFallbackFont`(某个字符换了字体)、`OnLinkClick` 和 `OnFollowLink`(点了链接、要跟到书签之前)、`OnObjectClick` 和 `OnObjectDblClick`(点了图片)、`OnContentSizeChange`(内容尺寸变了)、`OnLoadProgress`、`OnSaveProgress`、`OnFindProgress`、`OnFindDone`、`OnReplaceDone`。
- **`TTyCustomRichEdit` 的虚方法**：`CreateDocument`、`CreateDevice`、`CreateLayouter`(换文档、测量绘制的设备、排版器)；`RunUserEdit`(看到用户的每一次修改)；`CommandRefusal`、`EditRefused`(怎么说拒绝)；`PlainTextDocument`；`ShowTextMenu`(右键菜单)；`DoChange`、`DoSelectionChange`、`DoZoomChange`；剪贴板读写的几个方法。
- **命令**：自己写一个 `TTyRichCommand` 的子类，交给 `Document.Execute`，它就是一步撤销。
- **标尺**：`DrawMarker`、`DrawTickLabel`、`Snap` 是虚方法；`OnMarkerChanging`(可以不让改)、`OnMarkerChanged`。
- **动作**：子类覆盖 `UpdateOn`、`ExecuteOn`；插入图片的 `AskFileName`、查找替换的 `ShowDialog` 和 `ShowNotFound` 是虚方法，可以换成程序自己的界面。
- **自己的工具栏**：不用这套动作也行，`ApplyCharacterFormat`、`ApplyParagraphFormat`、各个 `Can…`、`AddHandlerOnParagraphView`(什么时候该再问一次)、`ParagraphView` 都是公开的，标尺和动作只用这些公开的调用。
