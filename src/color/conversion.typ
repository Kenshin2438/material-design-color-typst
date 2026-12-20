// SPDX-License-Identifier: Apache-2.0
// Copyright 2021 Google LLC
// 改编自 Material Color Utilities 的 utils/color_utils.js。
// 线性 sRGB 和相对亮度 Y 均在 0–1；CIE L* 在 0–100。对比度和色温使用相同的白点。
#let luminance(tone) = if tone <= 8 { tone * 27 / 24389 } else { calc.pow((tone + 16) / 116, 3) }
#let lightness(y) = if y <= 216 / 24389 { y * 24389 / 27 } else { 116 * calc.root(y, 3) - 16 }
#let relative-y((r, g, b)) = 0.2126 * r + 0.7152 * g + 0.0722 * b

#let srgb-channels(c) = rgb(c).components(alpha: false).map(v => int(calc.round(float(v) * 255)))
#let rgb8-from-linear(linear) = rgb(..linear.map(v => {
  v = calc.clamp(v, 0, 1)
  let channel = if v <= 0.0031308 { 12.92 * v } else { 1.055 * calc.pow(v, 1 / 2.4) - 0.055 }
  int(calc.round(channel * 255))
}))

// 与 MCU 一致，从 8 位 sRGB 计算线性分量；避免颜色空间往返引入额外舍入。
#let linear-rgb(c) = srgb-channels(c).map(channel => {
  let v = channel / 255
  if v <= 0.040449936 { v / 12.92 } else { calc.pow((v + 0.055) / 1.055, 2.4) }
})

// CAM16 和 CIELAB 共用 D65 白点。与 MCU 一样，先将线性分量缩放到 0–100，再转 XYZ。
#let xyz-d65(linear) = {
  let (r, g, b) = linear.map(v => v * 100)
  (
    0.41233895 * r + 0.35762064 * g + 0.18051042 * b,
    relative-y((r, g, b)),
    0.01932141 * r + 0.11916382 * g + 0.95034478 * b,
  )
}

// 色温模型只需要 CIELAB 的 a*、b* 两个色度轴。
#let lab-axes(c) = {
  let (x, y, z) = xyz-d65(linear-rgb(c))
  let f(v) = if v > 216 / 24389 { calc.pow(v, 1 / 3) } else { (24389 / 27 * v + 16) / 116 }
  let fy = f(y / 100)
  (500 * (f(x / 95.047) - fy), 200 * (fy - f(z / 108.883)))
}
