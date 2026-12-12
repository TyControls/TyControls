# 内置 Lucide 图标

[English](lucide.en.md) · [图标示例](../../examples/classic/icons/)

单元 `tyControls.Icons.Lucide` 内嵌字体和图标名映射。控件有 `IconFont` 和 `GlyphName` 时直接指定字形。控件通过 `Images` 取图时，用图像列表提供所需的图标。

## TTyLucideIconFont

把 `TTyLucideIconFont` 放在窗体上，将 [TTyCharImage](charimage.md) 的 `IconFont` 指向它，再从 `GlyphName` 中选择 `search`。内置名称已经可用，`FontFile` 和 `Glyphs` 都可以留空。

也可以在 `uses` 中加入 `tyControls.Icons.Lucide`，直接使用该单元管理的共享实例 `TyLucideFont`。应用无需释放它。

```pascal
CharImage1.IconFont := TyLucideFont;
CharImage1.GlyphName := 'search';
```

`TyLucideCodepoint(Name)` 按名称查询码点，找不到时返回 `0`。要列出所有内置名称，按 `0` 到 `TyLucideGlyphCount - 1` 的顺序调用 `TyLucideGlyphName(I)`。要加载自己的字体，参见 [TTyIconFont](iconfont.md)。

## TTyLucideImageList

`TTyLucideImageList` 已经关联内置字体，初始的 `Names` 为空。在设计器中右键打开图标浏览器，或直接编辑 `Names`，每行填一个名称。将控件的 `Images` 关联到该列表，即可用 `ImageName` 或从 0 开始的 `ImageIndex` 选图。

下面用一个空列表 `Icons` 为两个按钮提供图标。`Names.Text` 会替换整个列表，修改顺序也会改变序号。

```pascal
Icons.Names.Text := 'folder-open' + LineEnding + 'save';
OpenButton.Images := Icons;
OpenButton.ImageName := 'folder-open';
SaveButton.Images := Icons;
SaveButton.ImageIndex := 1;
```

`DefaultSize` 决定默认尺寸，`GlyphColor` 控制字形颜色。批量添加、禁用态图标和多分辨率的用法见 [TTyVirtualImageList](imagecollection.md#4-ttyvirtualimagelist-api)。

这两个组件的 `License` 属性都能在设计期查看图标许可。项目附带的许可文本见 [THIRD-PARTY-NOTICES.md](../../THIRD-PARTY-NOTICES.md)。
