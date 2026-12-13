# 园区能源运行总览 · Campus energy overview

[中文](#运行示例) · [English](#running-the-example) · [Light and dark screenshots](../../../docs/gallery.en.md#modern-energy)

## 运行示例

安装 TyControls 后，在 Lazarus 中打开 [energy.lpi](energy.lpi)，或在本目录执行 `lazbuild energy.lpi`。程序生成在 `lib/<CPU>-<OS>/` 下。Win64 上可以直接运行以下命令。

```powershell
.\lib\x86_64-win64\energy.exe --lang zh_CN --fullscreen
```

- 默认跟随系统语言，支持 `--lang zh_CN` 和 `--lang en`。单独分发时把 `languages` 目录复制到程序旁边。插图和样式表已嵌入程序。
- 按 **F11** 或点击右上角的全屏按钮切换全屏，按 **Esc** 返回。横屏按 1920 × 1080 设计，竖屏时能流图和负荷对比各占一行。
- 在窗口标题栏选强调色，在大屏右上角切换明暗或暂停模拟。暂停保留当前读数，仍可切换日、周、月。日视图比较今日与昨日的负荷，周、月视图比较本期与上期的每日峰值。
- 示例离线循环模拟 12 月 12 日 14:30 至 15:00 的运行情况。五个分区负荷之和等于园区负荷，电网补足光伏和储能放电后的差额。累计用电量、发电量及费用为估算值。

## Running the example

With TyControls installed, open [energy.lpi](energy.lpi) in Lazarus or run `lazbuild energy.lpi` in this directory. Find the executable in `lib/<CPU>-<OS>/`. On Win64, run the following command to start an English presentation.

```powershell
.\lib\x86_64-win64\energy.exe --lang en --fullscreen
```

- The default language follows the OS. Use `--lang zh_CN` or `--lang en` to override it. When moving the executable, copy the `languages` folder alongside it. The illustration and stylesheet are embedded.
- Press **F11** or use the full-screen button to toggle presentation mode. **Esc** restores the window. The layout targets 1920 × 1080, with separate rows for power flow and load comparison on portrait displays.
- Pick an accent in the window title bar. The upper-right buttons switch appearance and pause or resume the simulation. The period switch remains available while paused. Day compares intraday demand with yesterday. Week and Month compare daily peaks with the previous period.
- The offline replay loops from 14:30 to 15:00 on December 12. The five zones add up to total demand. The grid supplies the remainder after solar generation and battery discharge. Energy and cost totals are estimates.

## Source

- [energy_data.pas](energy_data.pas) supplies the readings, comparison series and event history.
- [energy_window.lfm](energy_window.lfm) and [energy_window.pas](energy_window.pas) connect the timer to the chart, sparklines, progress bars, segmented control and paint panels.
- [energy_visuals.pas](energy_visuals.pas) draws the diagrams with `TTyPainter`. [campus.png](assets/campus.png) contains four unlabelled illustrations created with OpenAI image generation. Text and power paths are drawn at runtime.
- After changing [energy.tycss](energy.tycss), run `python ../sync_design_themes.py energy` here to update the Lazarus design preview.
