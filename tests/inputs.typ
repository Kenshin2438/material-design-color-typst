#import "../lib.typ": material-colors

// 基准：@material/material-color-utilities 0.4.0，SchemeTonalSpot，2021，phone，contrast=0。
#let theme = material-colors("#0066b1")
#assert.eq(theme.source, rgb("0066b1"))
#assert.eq(theme.light,  material-colors(theme.source).light)

#assert.eq(theme.light.primary,              rgb("38608f"))
#assert.eq(theme.light.on-primary-container, rgb("1d4875"))
#assert.eq(theme.light.error,                rgb("ba1a1a"))
#assert.eq(theme.dark.primary,               rgb("a2c9fe"))
#assert.eq(theme.dark.surface,               rgb("111418"))
#assert.eq(theme.light.outline,              rgb("73777f"))
#assert.eq(theme.light.primary,              (theme.palettes.primary)(40))

// 同一颜色经过不同颜色空间往返后，应从相同的 8 位 sRGB 值生成角色。
#for space in (color.linear-rgb, color.hsl, color.hsv, oklab, oklch) {
  let t = material-colors(space(theme.source))
  assert.eq(t.light, theme.light)
  assert.eq(t.dark,  theme.dark)
}

#let fractional = rgb(10%, 30%, 50%)
#assert.eq(
  material-colors(fractional).source.components(),
  fractional.components()
)
#assert.eq(
  material-colors(fractional).light,
  material-colors(rgb(26, 77, 128)).light
)
