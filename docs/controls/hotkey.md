# TTyHotKey

`TTyHotKey` 是快捷键输入框，对应 VCL 的 `THotKey`,位于组件面板的 **TyControls Edits** 页。用户在框里按下一个组合键，比如 `Ctrl+S`,框里就显示这个组合键，`HotKey` 就是它的值，可以直接赋给动作或菜单项的 `ShortCut`。

它看上去就是一个输入框，主题规则用 `TyEdit`,没有新增主题键。文字可以选中和复制，但不能直接打字。要派生自己的控件，继承 `TTyCustomHotKey`。

## 属性

| 属性 | 默认值 | 用途 |
|---|---|---|
| `HotKey` | 0 | 快捷键，类型是 `TShortCut`。0 表示没有，框里显示灰色的「无」。显示的文字由 LCL 的 `ShortCutToText` 生成，随界面语言翻译 |
| `InvalidKeys` | `[hcNone, hcShift]` | 不允许单独使用的修饰键组合：`hcNone` 是不带修饰键，`hcShift` 是只带 Shift,依此类推到 `hcShiftCtrlAlt`。用户按下这里列出的组合时，改用 `Modifiers` 里的修饰键 |
| `Modifiers` | `[hkAlt]` | 组合不允许时换上的修饰键。默认设置下，单按 `A` 或 `Shift+A` 得到的是 `Alt+A`,和 VCL 一样 |
| `ReadOnly` | `False` | 为 `True` 时不接收按键，按键照常交给窗体 |
| `OnChange` | | `HotKey` 改变时触发，用户按键和程序赋值都会触发。只按住修饰键时显示的中间状态不触发 |

`hkMeta` 和 `scMeta` 对应 macOS 的 Command 键，它不参与 `InvalidKeys` 的判断。

## 按键规则

- 按下修饰键加一个键，`HotKey` 就是这个组合。所有按键都由它接收，窗体和动作的快捷键不会因此被触发(单按 Enter、Esc 例外，见下)。
- 只按住修饰键时，框里显示已按住的部分，比如 `Ctrl+`;松开后恢复显示当前的快捷键。
- **Tab** 和 **Shift+Tab** 不会被接收，照常移动焦点，这一点和 VCL 一样。`Ctrl+Tab` 这类带其他修饰键的会被接收。
- 单按 **Enter** 和 **Esc** 先交给别人，没人要才记成快捷键，顺序和 VCL 一样：
  1. 先问外层容器(LCL 的 `ChildKey`,从父控件一路往外问)。比如放在 `TTyDBCtrlGrid` 面板里时，Enter 由网格接走、退出编辑状态,Esc 由网格接走、取消当前记录；自己写的容器重写 `ChildKey` 接走这两个键也一样。
  2. 再看窗体：Enter 看默认控件(比如 `Default` 为 `True` 的按钮),Esc 看取消控件(`Cancel` 为 `True` 的按钮),它可用、可见时不接收，交给窗体去按这个按钮。判断条件和 LCL 的 `TApplication.DoReturnKey` / `DoEscapeKey` 一样。
  3. 都没人要时，记成快捷键 `Enter` 或 `Esc`。

  如果窗体或动作把单按 Enter / Esc 设成了快捷键，它会先于这三步触发，和 VCL 一样。

  `Ctrl+Enter` 这类带修饰键的总是被接收。
- **空格**和 **Delete** 记成快捷键，只带实际按住的修饰键，不套用 `InvalidKeys` 的规则：单按空格就是 `Space`,`Shift+Delete` 就是 `Shift+Del`,和 VCL 一样。
- 单按 **Backspace** 清除快捷键(`HotKey` 变为 0),这是用键盘清除的唯一办法。这一点和 VCL 不同，见下面的迁移说明。带修饰键的 Backspace(比如 `Ctrl+Backspace`)仍然可以设为快捷键。
- 这个框不用输入法：开着中文输入法时按字母，录到的也是那个键，不会进入组字（Windows 和 Qt 上关掉了这个控件的输入法，GTK2 本来就没有；GTK3 和 macOS 上还没处理，要先切到英文）。
- 输入法正在处理按键时发来的 `VK_PROCESSKEY` 不会被设为快捷键。
- 应用的 `OnKeyDown` 先运行，把 `Key` 清零后这个键就不会被设为快捷键。

派生类可以重写 `ApplyRules`(按下的键怎样变成快捷键，可以在这里拒绝某些键)和 `HotKeyChanged`。

## 用法

```pascal
uses tyControls.HotKey;

procedure TForm1.HotKey1Change(Sender: TObject);
begin
  actSave.ShortCut := HotKey1.HotKey;
end;
```

## 从 VCL 的 THotKey 迁移

把类名 `THotKey` 改成 `TTyHotKey`,`uses` 里的 `Vcl.ComCtrls` 换成 `tyControls.HotKey`。`HotKey`、`InvalidKeys`、`Modifiers`、`OnChange` 的用法相同。不同的地方：

- `HotKey` 默认是 0(显示「无」)。VCL 的默认值会显示成 `Alt+A`,迁移的窗体没有写 `HotKey` 这一行时会不一样。
- `Modifiers` 里没有 `hkExt`,改为 `hkMeta`(Command / Win 键)。
- 单按 Backspace 是清除快捷键。VCL 的 `THotKey` 会把它记成快捷键 `BkSp`,那样用户就没法用键盘清除了，所以这里有意保留了这个不同。空格、Delete、Enter、Esc、Tab 的处理和 VCL 一样。
