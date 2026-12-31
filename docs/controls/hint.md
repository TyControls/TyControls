# TTyHint

主题化的气泡提示（tooltip），用当前 `.tycss` 主题的 `TyHint` 样式绘制圆角表面 + 文本，
**替换原生 LCL tooltip、全应用生效**。

`TTyHint` 是非可视组件：只要在窗体上放一个（或运行期 `TTyHint.Create`），它就把内部的
`TTyHintWindow` 安装为 LCL 全局 `HintWindowClass`，此后每个控件的 `Hint` 都用主题化窗口显示。
多个实例引用计数，最后一个释放时恢复原来的类。

## 属性

| 属性 | 说明 |
|------|------|
| `Active` | 为 `True`（默认）时安装主题化提示窗口；设计期不安装。 |
| `Controller` | 提示的样子取自哪个控制器；空时用默认控制器（`TyDefaultController`）。3.0.7 起有效（#815），更早的版本总是用默认控制器。 |

### 有几个 `TTyHint` 时用哪一个

- 控件所在的框架（`TFrame`）或窗体上有自己的 `TTyHint`（`Owner` 是那个框架或窗体）时，用它的 `Controller`。框架上和窗体上都有时，用里层的。下拉列表、弹出面板、菜单、飞出窗口里的控件，算在打开它们的窗体上。普通窗体自己没有 `TTyHint` 时也这样找：它的 `PopupParent`，没设就是它的 `Owner`，是别的窗体（或那个窗体上的控件）时，用那个窗体的。比如 `TForm2.Create(Form1)` 建出来的窗体跟 `Form1` 的样子走，`Application` 拥有的窗体不受影响。
- 没有时，用最后激活的那一个。所以只在主窗体上放一个，全应用的提示就都是它的样子。
- `Active` 为 `False` 的不算。释放掉的也不算，它原来管的提示改按上面两条找；一个都不剩时恢复 LCL 自己的提示。`Controller` 被释放后，提示改用默认控制器。

表格拖动滑块时的提示也按这个规则。

## 用法

```pascal
uses tyControls.Hint;

// 放一个即可（设计期拖放，或运行期创建）：
FHint := TTyHint.Create(Self);

// 控件照常设置 Hint / ShowHint：
Button1.Hint := '保存当前文档';
Button1.ShowHint := True;
```

## 主题

`TyHint` 令牌（`background` / `color` / `border` / `border-radius` / `padding` / `font-size`）决定气泡外观，
存在于全部内置主题。

## 说明

- 提示窗口按主题圆角（`SetWindowRgn`）；Wayland 无 XShape 时退化为方角（表面色填角，视觉干净）。
- 只有纯尺寸几何 `TyHintContentRect` 可 headless 单测；实际渲染需真机验证。
- 参见 [[TTyBalloonHint]]（显式调用的带指针气泡标注）。
