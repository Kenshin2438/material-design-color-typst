#import "../lib.typ": material-colors
#import "../src/roles/contrast.typ": ratio-of

// 基准：默认的 2021 TonalSpot 方案；核对接近白点的色域边界，尤其是黄色色板的 T99。
#assert.eq((material-colors("#ff0").palettes.primary)(99),    rgb("ffffd6"))
#assert.eq((material-colors("#ff0").palettes.secondary)(99),  rgb("fffdea"))
#assert.eq((material-colors("#6750a4").palettes.primary)(99), rgb("fffbff"))

// 白色种子的彩度很低，检查 Vibrant 次色板在 T25 的舍入结果。
#assert.eq(
  (material-colors("#fff", variant: "vibrant").palettes.secondary)(25),
  rgb("17404f")
)

// 以线性 sRGB 计算相对亮度。
#let luminance(c) = {
  let (r, g, b) = color.linear-rgb(c).components(alpha: false).map(float)
  0.2126 * r + 0.7152 * g + 0.0722 * b
}

// 与 MCU 相同，计算对比度前将色调限制在有效范围内。
#assert.eq(ratio-of(-10, 110), 21)

/*
 * 默认方案下，各组文字与底色的对比度至少为 4.5:1。这里用实际输出的 RGB 计算相对亮度，
 * 不直接用目标色调估算。例如 #0066b1 的默认浅色容器与文字，按 T90、T30 估算为 7.24:1，
 * 按 8 位量化后的 #d2e4ff、#1d4875 重算则为 7.28:1。
 */
#for seed in ("#6750a4", "#f00", "#0f0", "#00f", black, gray, white) {
  let t = material-colors(seed)
  assert.eq(t.light.primary-fixed, t.dark.primary-fixed)

  for c in (t.light, t.dark) {
    assert(c.values().all(v => type(v) == color))
    for role in ("primary", "secondary", "tertiary", "error", "surface") {
      for name in (role, role + "-container") {
        let bg = luminance(c.at(name))
        let fg = luminance(c.at(
          if role == "surface" { "on-surface" } else { "on-" + name }
        ))
        assert((calc.max(fg, bg) + 0.05) / (calc.min(fg, bg) + 0.05) >= 4.5)
      }
    }
  }
}

// 逐级检查一套完整色板，从黑到白亮度不下降。
#for tone in material-colors("#6750a4").palettes.values() {
  assert.eq(tone(0),   rgb("000"))
  assert.eq(tone(100), rgb("fff"))

  let levels = range(101).map(i => luminance(tone(i)))
  assert.eq(levels, levels.sorted())
}
