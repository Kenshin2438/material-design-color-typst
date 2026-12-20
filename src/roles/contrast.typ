// SPDX-License-Identifier: Apache-2.0
// Copyright 2022, 2023 Google LLC
// 两版角色共用的对比度算法。参考 Google Material Color Utilities（Apache-2.0）：
// contrast/contrast、dynamiccolor/contrast_curve 和 dynamiccolor/dynamic_color。
#import "../color/conversion.typ": luminance, lightness

// 在低、标准、中、高四个锚点（-1、0、0.5、1）间连续插值。
#let curve(level, low, normal, medium, high) = {
  if level < 0 { normal + (normal - low) * level }
  else if level < 0.5 { normal + (medium - normal) * (2 * level) }
  else { medium + (high - medium) * (2 * level - 1) }
}

#let ratio-of(a, b) = {
  let a = calc.clamp(a, 0, 100)
  let b = calc.clamp(b, 0, 100)
  (luminance(calc.max(a, b)) + 0.05) / (luminance(calc.min(a, b)) + 0.05)
}

// 反解 WCAG 亮度比并留 0.4 色调的量化余量。none 表示该方向无法达到目标。
#let candidate(bg, ratio, lighter) = {
  let y = luminance(bg) + 0.05
  let tone = if lighter { lightness(y * ratio - 0.05) + 0.4 } else { lightness(y / ratio - 0.05) - 0.4 }
  if tone >= 0 and tone <= 100 { tone }
}

#let foreground(bg, ratio) = {
  let light = candidate(bg, ratio, true)
  let dark = candidate(bg, ratio, false)
  if light == none { light = 100 }
  if dark == none { dark = 0 }
  let lr = ratio-of(light, bg)
  let dr = ratio-of(dark, bg)
  if calc.round(bg) < 60 {
    // 高对比度时黑白都可能不达标，接近时仍优先浅色，避免来回翻转。
    if lr >= ratio or lr >= dr or (dr < ratio and dr - lr < 0.1) { light } else { dark }
  } else if dr >= ratio or dr >= lr { dark } else { light }
}

#let adjust(level, tone, background, ratio, second: none) = {
  if level < 0 or ratio-of(tone, background) < ratio { tone = foreground(background, ratio) }
  if second == none or (ratio-of(tone, background) >= ratio and ratio-of(tone, second) >= ratio) {
    return tone
  }
  // fixed 和 fixed-dim 共用文字，须在两种底色上都可读。
  let lower = calc.min(background, second)
  let light = candidate(calc.max(background, second), ratio, true)
  let dark = candidate(lower, ratio, false)
  if calc.round(lower) < 60 { return if light == none { 100 } else { light } }
  if dark != none { dark } else if light != none { light } else { 0 }
}
