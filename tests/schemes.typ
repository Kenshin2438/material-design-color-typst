#import "../lib.typ": material-colors, variants, variants-2025

// 基准：@material/material-color-utilities 0.4.0，2021 和 2025 的 phone 方案。
#let seed = rgb("0066b1")

// 同一蓝色种子，依次核对浅色的 primary / tertiary，覆盖色相旋转、色温选色和无彩度色板。
#let expected = (
  tonal-spot:  ("406189", "625983"),
  expressive:  ("1261a5", "016e39"),
  vibrant:     ("005da3", "7e3f9f"),
  neutral:     ("575f6b", "5a5d78"),
  monochrome:  ("000000", "3b3b3b"),
  fidelity:    ("004e89", "7b3a00"),
  content:     ("004e89", "6d3284"),
  rainbow:     ("1160a4", "6c5677"),
  fruit-salad: ("006971", "38608f"),
)

#assert.eq(variants.sorted(), expected.keys().sorted())
#for (name, pair) in expected {
  let t = material-colors(seed, spec: "2025", variant: name)
  assert.eq((t.light.primary, t.light.tertiary), pair.map(rgb))
  assert.eq(t.light.keys().sorted(), t.dark.keys().sorted())

  if name in variants-2025 {
    assert.eq(t.spec,        "2025")
    assert.eq(t.light.len(), 53)
    for role in ("primary-dim", "secondary-dim", "tertiary-dim", "error-dim") {
      assert.eq(type(t.dark.at(role)), color)
    }
  } else {
    assert.eq(t.spec,        "2021")
    assert.eq(t.light.len(), 49)
  }
}

// 变体名 expressive 不代表启用 2025 规范。覆盖对比度端点和锚点之间的插值。
#let expressive = material-colors.with(seed, variant: "expressive")
#for (level, old, new) in (
  (   -1, "597f3d", "1261a5"),
  (-0.35, "4c7131", "1261a5"),
  (    0, "446829", "1261a5"),
  ( 0.25, "2f5216", "00518e"),
  (  0.5, "1c3e03", "004479"),
  ( 0.72, "183900", "003561"),
  (    1, "153300", "002546")
) {
  assert.eq(expressive(contrast: level).light.primary,               rgb(old))
  assert.eq(expressive(spec: "2025", contrast: level).light.primary, rgb(new))
}

#let modern = expressive(spec: "2025", contrast: 0.5)
#assert.eq(modern.dark.on-primary,   rgb("12416d"))
#assert.eq(modern.light.primary-dim, rgb("003967"))

// 2025 的浅、深色方案可以使用不同的色板。
#let spot = material-colors(seed, spec: "2025")
#assert.eq(spot.dark.primary, (spot.dark-palettes.primary)(80))
#assert.ne(spot.dark.primary, (spot.palettes.primary)(80))

// 黄色主色在新版 Expressive 中有独立的上限，青色则限制亮端色调。
#assert.eq(
  material-colors("#ff0", spec: "2025", variant: "expressive").light.primary,
  rgb("3e3e00")
)
#assert.eq(
  material-colors("#0ff", spec: "2025", variant: "expressive").dark.primary,
  rgb("e2fffe")
)

// 种子色先量化为 8 位 sRGB，再按 MCU 的传递函数转换，避免末位通道漂移。
#assert.eq(
  material-colors("#00ff80", variant: "neutral", contrast: -1).dark.on-tertiary-fixed,
  rgb("b5cab4")
)
