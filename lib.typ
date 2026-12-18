// Material 3，单种子色、phone 规范。完整色卡见 examples/color-chart.typ。
// #import "lib.typ": material-colors
// #let theme = material-colors("#0066b1", spec: "2025", variant: "expressive", contrast: 0.5)
// #let c = theme.light  // 或 theme.dark。on-* 用于对应底色上的文字或图标。
// #block(fill: c.primary-container, inset: 6pt, text(fill: c.on-primary-container)[示例])
// #let accent = theme.palettes.primary  // accent(65) 返回色调为 65 的浅色方案颜色。
// #let night = theme.dark-palettes.primary  // 2025 的深色方案可能用不同彩度。

#import "src/palettes.typ": variants-2025, variants

// seed 为不透明 Typst 颜色或十六进制字符串；source 是种子色的 sRGB 表示，不一定等于 primary。
// 默认保留 2021 版原有配色。contrast 在 -1、0、0.5、1（低、标准、中、高）间插值。
#let material-colors(seed, variant: "tonal-spot", contrast: 0, spec: "2021") = {
  import "src/color/conversion.typ": rgb8
  import "src/color/hct.typ": describe
  import "src/palettes.typ": resolve-spec, palette-pair, scales
  import "src/roles/spec-2021.typ" as classic
  import "src/roles/spec-2025.typ" as modern

  assert(type(seed) in (color, str), message: "请传入 Typst 颜色或十六进制色值。")
  let source = rgb(seed)
  assert(source.components().last() == 100%, message: "种子色必须不透明。")
  let spec = resolve-spec(spec, variant)
  assert(type(contrast) in (int, float) and contrast >= -1 and contrast <= 1,
    message: "contrast 应为 -1 到 1 之间的数值。")
  let hct = describe(rgb8(source))
  let (light, dark) = palette-pair(hct, variant, spec)
  // 仅旧版 Fidelity / Content 的角色计算还需要原色的实际色调。
  let roles = if spec == "2025" { modern.roles } else { classic.roles.with(hct) }
  (
    source: source, variant: variant, contrast: contrast, spec: spec,
    light: roles(light, variant, false, contrast), dark: roles(dark, variant, true, contrast),
    palettes: scales(light), dark-palettes: scales(dark),
  )
}
