/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright 2022, 2023 Google LLC
 * 两版角色共用的对比度算法。参考 Google Material Color Utilities（Apache-2.0）：
 * contrast/contrast、dynamiccolor/contrast_curve 和 dynamiccolor/dynamic_color。
 */
#import "../color/conversion.typ": luminance, lightness

/*
 * contrast: 0 表示使用标准目标，并不是要求对比度为零。
 * 在低、标准、中、高四个锚点（−1、0、0.5、1）间做分段线性插值。
 */
#let curve(level, low, normal, medium, high) = {
  if level < 0 { normal + (normal - low) * level }
  else if level < 0.5 { normal + (medium - normal) * (2 * level) }
  else { medium + (high - medium) * (2 * level - 1) }
}

/*
 * 先将色调限制在 [0, 100]，再用 luminance 换成相对亮度，按 WCAG 计算对比度。
 * 规定的偏移量 0.05 让黑色作分母时也有有限结果。相同亮度为 1:1，白对黑为 21:1。
 * 以默认浅色方案的 primary-container 和 on-primary-container 为例：
 *
 *   对比度     = (较亮的 Y + 0.05) / (较暗的 Y + 0.05)
 *   容器 T90   Y ≈ 0.76303
 *   文字 T30   Y ≈ 0.06236
 *   对比度     ≈ (0.76303 + 0.05) / (0.06236 + 0.05) ≈ 7.24:1
 */
#let ratio-of(a, b) = {
  let a = calc.clamp(a, 0, 100)
  let b = calc.clamp(b, 0, 100)
  (luminance(calc.max(a, b)) + 0.05) / (luminance(calc.min(a, b)) + 0.05)
}

/*
 * 反解 WCAG 亮度比，得到浅色文字的最低亮度或深色文字的最高亮度：
 *
 *   浅色：Y文字 ≥ (Y背景 + 0.05) × ratio − 0.05
 *   深色：Y文字 ≤ (Y背景 + 0.05) / ratio − 0.05
 *
 * 例如 T60 文字放在 T90 容器上，对比度只有 2.45:1。要达到 4.5:1，深色分支给出：
 *
 *   Y文字 ≤ (0.76303 + 0.05) / 4.5 − 0.05 ≈ 0.13067
 *   T文字 ≈ lightness(0.13067) − 0.4      ≈ 42.46
 *
 * 换回色调后，浅色加 0.4，深色减 0.4，给最后的 8 位量化留余量。超出 [0, 100] 则返回 none，
 * 表示该方向无法达到目标。foreground 比较两个方向，选择可用的前景色调。
 */
#let candidate(bg, ratio, lighter) = {
  let y    = luminance(bg) + 0.05
  let tone = if lighter { lightness(y * ratio - 0.05) + 0.4 } else { lightness(y / ratio - 0.05) - 0.4 }
  if tone >= 0 and tone <= 100 { tone }
}

#let foreground(bg, ratio) = {
  let light = candidate(bg, ratio, true)
  let dark  = candidate(bg, ratio, false)
  if light == none { light = 100 }
  if dark  == none { dark  = 0 }

  let lr = ratio-of(light, bg)
  let dr = ratio-of(dark,  bg)
  if calc.round(bg) < 60 {
    // 高对比度时黑白都可能不达标，接近时仍优先浅色，避免来回翻转。
    if lr >= ratio or lr >= dr or (dr < ratio and dr - lr < 0.1) {
      light
    } else {
      dark
    }
  } else if dr >= ratio or dr >= lr {
    dark
  } else {
    light
  }
}

#let adjust(level, tone, background, ratio, second: none) = {
  if level < 0 or ratio-of(tone, background) < ratio {
    tone = foreground(background, ratio)
  }
  if second == none or (ratio-of(tone, background) >= ratio and ratio-of(tone, second) >= ratio) {
    return tone
  }

  // fixed 和 fixed-dim 共用文字，须在两种底色上都可读。
  let lower = calc.min(background, second)
  let light = candidate(calc.max(background, second), ratio, true)
  let dark  = candidate(lower, ratio, false)
  if calc.round(lower) < 60 { return if light == none { 100 } else { light } }
  if dark != none { dark } else if light != none { light } else { 0 }
}
