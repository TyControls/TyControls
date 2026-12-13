# 园区能源运行总览 · Campus energy overview

[中文](#运行示例) · [English](#running-the-example) · [Light and dark screenshots](../../../docs/gallery.en.md#modern-energy)

## 运行示例

在 Lazarus 中安装或重新编译当前版本的 `tycontrols_dt` 设计包，再打开 [energy_window.lfm](energy_window.lfm)。如果对象查看器中没有 `TTySparkline.Values`，请先更新 IDE 中的控件包，避免用旧版本保存窗体时丢失新属性。

设计器显示 14:30 的静态读数。可以在对象树中展开各面板，编辑 `TTyChart.Series`、`TTySparkline.Values`、标签、图例、图片和分区进度条。能流图中的线路和光点也可单独选中。运行时复用这些控件，替换实时读数和高清插图，并播放能流动画。背景网格和线路光晕由运行时绘制。

安装 TyControls 后，在 Lazarus 中打开 [energy.lpi](energy.lpi)，或在本目录执行 `lazbuild energy.lpi`。程序生成在 `lib/<CPU>-<OS>/` 下。Win64 上可以直接运行以下命令。

```powershell
.\lib\x86_64-win64\energy.exe --lang zh_CN --fullscreen
```

- 默认跟随系统语言，支持 `--lang zh_CN` 和 `--lang en`。单独分发时把 `languages` 目录复制到程序旁边。插图和样式表已嵌入程序。
- 按 **F11** 或点击右上角的全屏按钮切换全屏，按 **Esc** 返回。横屏按 1920 × 1080 设计，竖屏时能流图和负荷对比各占一行。
- 在窗口标题栏选强调色，在大屏右上角切换明暗或暂停模拟。暂停保留当前读数，仍可切换日、周、月。日视图比较今日与昨日的负荷，周、月视图比较本期与上期的每日峰值。
- 示例离线循环模拟 12 月 12 日 14:30 至 15:00 的运行情况。五个分区负荷之和等于园区负荷，电网补足光伏和储能放电后的差额。累计用电量、发电量及费用为估算值。

## Running the example

Install or rebuild the current `tycontrols_dt` design package in Lazarus before opening [energy_window.lfm](energy_window.lfm). If the Object Inspector lacks `TTySparkline.Values`, update the IDE package before saving the form so the new properties survive.

The designer shows the 14:30 readings. Expand the panels in the component tree to edit `TTyChart.Series`, `TTySparkline.Values`, labels, legends, pictures and zone progress bars. The power lines and moving dots are individually selectable. The application updates these same controls with live readings and higher-resolution artwork, animates the dots and paints the floor grid and glow.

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
- [energy_window.lfm](energy_window.lfm) holds the initial data and layout. [energy_window.pas](energy_window.pas) connects the timer and the period switch to the controls.
- [energy_visuals.pas](energy_visuals.pas) scales the form from its saved bounds, arranges portrait displays and animates the flow diagram. [campus.png](assets/campus.png) contains four unlabelled illustrations created with OpenAI image generation.
- After changing [energy.tycss](energy.tycss), run `python ../sync_design_themes.py energy` here to update the Lazarus design preview.
