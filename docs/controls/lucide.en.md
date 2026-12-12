# Bundled Lucide icons

[中文](lucide.md) · [Icons example](../../examples/classic/icons/)

The `tyControls.Icons.Lucide` unit embeds the font and the icon names. Use the font directly for controls with `IconFont` and `GlyphName`. Use an image list for controls that take an `Images` property.

## TTyLucideIconFont

Drop a `TTyLucideIconFont` on the form, assign it to the `IconFont` property of a [TTyCharImage](charimage.md) and choose `search` for `GlyphName`. The bundled names work with both `FontFile` and `Glyphs` left empty.

You can also add `tyControls.Icons.Lucide` to your `uses` clause and use the shared `TyLucideFont` instance. The unit manages its lifetime.

```pascal
CharImage1.IconFont := TyLucideFont;
CharImage1.GlyphName := 'search';
```

`TyLucideCodepoint(Name)` returns the code point for a name, or `0` for an unknown name. To list the names, call `TyLucideGlyphName(I)` for indices `0` through `TyLucideGlyphCount - 1`. For a custom font, see [TTyIconFont](iconfont.md).

## TTyLucideImageList

`TTyLucideImageList` already uses the bundled font. Its `Names` list starts empty. Right-click the component in the form designer to open the icon browser, or edit `Names` directly, one name per line. Assign the list to a control's `Images` property and choose an icon by `ImageName` or zero-based `ImageIndex`.

This example fills an empty list called `Icons` for two buttons. Assigning `Names.Text` replaces the whole list. Changing the order changes the indices.

```pascal
Icons.Names.Text := 'folder-open' + LineEnding + 'save';
OpenButton.Images := Icons;
OpenButton.ImageName := 'folder-open';
SaveButton.Images := Icons;
SaveButton.ImageIndex := 1;
```

`DefaultSize` sets the default size and `GlyphColor` controls the glyph color. For batch updates, disabled images and multiple resolutions, see [TTyVirtualImageList](imagecollection.md#4-ttyvirtualimagelist-api).

Both components expose a read-only `License` property in the Object Inspector. The project includes the license text in [THIRD-PARTY-NOTICES.md](../../THIRD-PARTY-NOTICES.md).
