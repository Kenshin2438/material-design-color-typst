/*
 * SPDX-License-Identifier: Apache-2.0
 * 依据 Material Color Utilities 0.4.0 的 dynamiccolor/dynamic_scheme.js。
 * 上游 Copyright 2022 Google LLC；Apache-2.0（https://www.apache.org/licenses/LICENSE-2.0）。
 */
#import "color/temperature.typ": temperature-tertiary
#import "color/conversion.typ": srgb-channels
#import "color/hct.typ": from-hct

// 2025 版只重新定义这四种变体，其余按 2021 版选色。
#let variants-2025 = ("tonal-spot", "expressive", "vibrant", "neutral")
#let variants      = variants-2025 + ("monochrome", "fidelity", "content", "rainbow", "fruit-salad")

#let resolve-spec(spec, variant) = {
  assert(variant in variants, message: "variant 可选：" + variants.join("、"))
  assert(type(spec) == str and spec in ("2021", "2025"), message: "spec 应为字符串 “2021” 或 “2025”。")
  if spec == "2025" and variant in variants-2025 { "2025" } else { "2021" }
}

#let is-yellow(h) = h >= 105 and h < 125

// 色板按需取色，不预生成 101 个色阶。2025 动态角色直接在 HCT 中调整彩度。
#let paint(p, tone) = {
  assert(
    type(tone) in (int, float) and tone >= 0 and tone <= 100,
    message: "色调 tone 应为 0 到 100 之间的数值。"
  )

  // 黄色色板的 T99 取 T98 与白色的 sRGB 均值。半整数须向上取整，不能直接用 mix。
  if tone == 99 and is-yellow(p.hue) {
    let channels = srgb-channels(from-hct(p.hue, p.chroma, 98))
    return rgb(..channels.map(v => calc.ceil((v + 255) / 2)))
  }
  from-hct(p.hue, p.chroma, tone)
}

/*
 * scales 将每组色板参数绑定到 paint，得到按色调取色的函数。注意区分两个 primary：
 *
 *   (theme.palettes.primary)(40)   自选色调 T40，范围从 0（黑）到 100（白）
 *   theme.light.primary            roles 已按用途选好的颜色，可直接传给 fill
 *
 * 改变 contrast 会影响角色选色，不会改变色板。2025 版的浅色和深色色板可能不同，
 * 深色方案应从 theme.dark-palettes 取色。
 */
#let scales(palettes) = palettes.map(p => paint.with(p))

#let wrap(h) = calc.rem-euclid(h, 360)

// 分段色相表取左闭右开区间；旋转表的数值是偏移，错误色表的数值是色相本身。
#let piecewise(h, limits, values) = {
  for i in range(values.len()) {
    if limits.at(i) <= h and h < limits.at(i + 1) { return values.at(i) }
  }
  h
}

#let rotated(h, limits, offsets) = wrap(h + piecewise(h, limits, offsets))

#let specs(primary, secondary, tertiary, neutral, neutral-variant, error: (25, 84)) = {
  let pair = ((h, c)) => (
    hue:    wrap(h),
    chroma: c
  )
  (
    primary:         pair(primary),
    secondary:       pair(secondary),
    tertiary:        pair(tertiary),
    neutral:         pair(neutral),
    neutral-variant: pair(neutral-variant),
    error:           pair(error),
  )
}

/*
 * material-colors("#0066b1") 默认使用 2021 版 tonal-spot。这里要区分三步：
 *
 *   describe    测量种子色，得到 (H, C, T) ≈ (255.93°, 51.42, 42.27)。
 *   phone-2021  保留主色相，指定目标彩度 36；roles 再为主色、容器、容器文字选 T40、T90、T30。
 *   from-hct    在 sRGB 色域中寻找目标颜色；用 describe 回测输出，实际彩度可能不同。
 *
 *   浅色角色             目标 H    目标 C    目标 T    输出 sRGB    实测 C
 *   primary              255.93°       36        40    #38608f       36.26
 *   primary-container    255.93°       36        90    #d2e4ff       20.39
 *
 * 目标彩度和起始色调是 Material 的设计选择，不能从种子色的 RGB 唯一推导出来。
 * 两个角色来自同一块主色板。容器颜色更淡，是因为 T90 时可显示的蓝色彩度更低，见 boundary。
 */
#let phone-2021(source, variant) = {
  let (h, c) = (source.hue, source.chroma)

  if variant in ("content", "fidelity") {
    let t = temperature-tertiary(source, variant == "fidelity")
    return specs(
      (h, c),
      (h, calc.max(c - 32, c / 2)),
      (t.hue, t.chroma),
      (h, c / 8),
      (h, c / 8 + 4)
    )
  }

  if variant == "expressive" {
    let stops = (0, 21, 51, 121, 151, 191, 271, 321, 360)
    let s     = rotated(h, stops, ( 45,  95, 45, 20, 45, 90, 45,  45))
    let t     = rotated(h, stops, (120, 120, 20, 45, 20, 15, 20, 120))
    return specs((h + 240, 40), (s, 24), (t, 32), (h + 15, 8), (h + 15, 12))
  }

  if variant == "vibrant" {
    let stops = (0, 41, 61, 101, 131, 181, 251, 301, 360)
    let s     = rotated(h, stops, (18, 15, 10, 12, 15, 18, 15, 12))
    let t     = rotated(h, stops, (35, 30, 20, 25, 30, 35, 30, 25))
    return specs((h, 200), (s, 24), (t, 32), (h, 10), (h, 12))
  }

  let fixed = (
    "fruit-salad": ((h - 50, 48), (h - 50, 36), (h,      36), (h, 10), (h, 16)),
    neutral:       ((h,      12), (h,       8), (h,      16), (h,  2), (h,  2)),
    "tonal-spot":  ((h,      36), (h,      16), (h + 60, 24), (h,  6), (h,  8)),
    rainbow:       ((h,      48), (h,      16), (h + 60, 24), (h,  0), (h,  0)),
    monochrome:    ((h, 0),) * 5,
  )
  if variant in fixed { return specs(..fixed.at(variant)) }
  panic("2021 不支持色板变体：" + variant)
}

#let phone-2025(h, variant, dark) = {
  let error-hue = piecewise(
    h,
    ( 0,  3, 13, 23, 33, 43, 153, 273, 360),
    (12, 22, 32, 12, 22, 32,  22,  12)
  )

  if variant == "tonal-spot" {
    let t = rotated(
      h,
      (  0, 20,  71, 161, 333, 360),
      (-40, 48, -32,  40, -32)
    )
    return specs(
      (h, if dark { 26 } else { 32 }),
      (h, 16),
      (t, 28),
      (h, 5),
      (h, 5 * 1.7),
      error: (error-hue, 60)
    )
  }

  if variant == "neutral" {
    let blue = 250 <= h and h < 270
    let t    = rotated(
      h,
      (  0, 38, 105, 161, 204, 278, 333, 360),
      (-32, 26,  10, -39,  24, -15, -32)
    )
    return specs(
      (h, if blue { 12 } else { 8 }),
      (h, if blue {  6 } else { 4 }),
      (t, 20),
      (h, 1.4),
      (h, 1.4 * 2.2),
      error: (error-hue, 50),
    )
  }

  if variant == "expressive" {
    let stops = (0, 105, 140, 204, 253, 278, 300, 333, 360)
    let s     = rotated(h, stops, (-160, 155, -100,  96,  -96, -156, -165, -160))
    let t     = rotated(h, stops, (-165, 160, -105, 101, -101, -160, -170, -165))
    let n     = rotated(
      h,
      ( 0, 71, 124, 253, 278, 300, 360),
      (10,  0,  10,   0,  10,   0)
    )
    let yellow = is-yellow(n)
    let nc     = if not dark { 18 } else if yellow { 6 } else { 14 }
    return specs(
      (h, if dark { 36 } else { 48 }),
      (s, if dark { 16 } else { 24 }),
      (t, 48),
      (n, nc),
      (n, nc * if yellow { 1.6 } else { 2.3 }),
      error: (error-hue, 64),
    )
  }

  if variant == "vibrant" {
    let s = rotated(
      h,
      (  0, 38, 105, 140, 333, 360),
      (-14, 10, -14,  10, -14)
    )
    let t = rotated(
      h,
      (  0, 38, 71, 105, 140, 161, 253, 333, 360),
      (-72, 35, 24, -24,  62,  50,  62, -72)
    )
    return specs(
      (h, 74),
      (s, 56),
      (t, 56),
      (s, 28),
      (s, 28 * 1.29),
      error: (error-hue, 80)
    )
  }

  panic("2025 不支持色板变体：" + variant)
}

// 旧版共享色板，不重复计算 Content 和 Fidelity 的 360 个色温样本。
#let palette-pair(source, variant, spec) = {
  if spec == "2025" {
    (
      light: phone-2025(source.hue, variant, false),
      dark:  phone-2025(source.hue, variant, true)
    )
  } else {
    let shared = phone-2021(source, variant)
    (
      light: shared,
      dark:  shared
    )
  }
}
