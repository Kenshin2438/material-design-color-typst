// 线性 sRGB 和相对亮度 Y 均在 0–1；CIE L* 在 0–100。对比度和色温使用相同的白点。
#let luminance(tone) = if tone <= 8 { tone * 27 / 24389 } else { calc.pow((tone + 16) / 116, 3) }
#let lightness(y) = if y <= 216 / 24389 { y * 24389 / 27 } else { 116 * calc.root(y, 3) - 16 }
#let relative-y((r, g, b)) = 0.2126 * r + 0.7152 * g + 0.0722 * b

// 由 Typst 处理 sRGB 传递函数。只在颜色进出 HCT 时量化，迭代始终使用线性分量。
#let linear-rgb(c) = color.linear-rgb(c).components(alpha: false).map(float)
#let srgb-channels(c) = rgb(c).components(alpha: false).map(v => int(calc.round(float(v) * 255)))
#let rgb8(c) = rgb(..srgb-channels(c))

// 色温模型只需要 D65 CIELAB 的 a*、b* 两个色度轴。矩阵和白点取自
// Material Color Utilities 的 utils/color_utils.js（Copyright 2021 Google LLC，Apache-2.0）。
#let lab-axes(c) = {
  let linear = linear-rgb(c)
  let (r, g, b) = linear
  let f(v) = if v > 216 / 24389 { calc.pow(v, 1 / 3) } else { (24389 / 27 * v + 16) / 116 }
  let x = f((0.41233895 * r + 0.35762064 * g + 0.18051042 * b) / 0.95047)
  let y = f(relative-y(linear))
  let z = f((0.01932141 * r + 0.11916382 * g + 0.95034478 * b) / 1.08883)
  (500 * (x - y), 200 * (y - z))
}
