# Printing dialogs · 打印对话框

Open `printdialogs_example.lpi` in Lazarus. The example requires `tycontrols` and `LCL`. The main package already depends on Lazarus’s `Printer4Lazarus`. The buttons open `TTyPrintDialog`, `TTyPrinterSetupDialog`, and `TTyPageSetupDialog`. They let you inspect and confirm settings without sending a print job. On a machine without a printer, they open the forms in preview mode. Use the title bar to change the theme while the program is running.

在 Lazarus 打开 `printdialogs_example.lpi`。本例只需引用 `tycontrols` 和 `LCL`。主包已依赖 Lazarus 自带的 `Printer4Lazarus`。三个按钮分别打开打印、打印机设置和页面设置对话框，可查看并确认设置。示例不会发送打印任务。没有安装打印机时会打开预览窗体。运行时可从标题栏切换主题。
