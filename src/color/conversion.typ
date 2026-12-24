/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright 2021 Google LLC
 * 改编自 Material Color Utilities 的 utils/color_utils.js。
 * 线性 sRGB 和相对亮度 Y 均在 0–1；CIE L* 在 0–100。对比度和色温使用相同的白点。
 */

/*
 * 相对亮度 Y 描述光的相对强度，HCT 色调 T 用 CIE L* 近似人感受到的明暗。
 * 增加同样多的光，在暗处比在亮处更容易察觉。luminance 和 lightness 互为逆函数：
 *
 *   luminance(T) = T × 27 / 24389       当 T ≤ 8
 *                = ((T + 16) / 116)³    其余情况
 *
 *   lightness(Y) = Y × 24389 / 27       当 Y ≤ 216 / 24389
 *                = 116 × ∛Y − 16        其余情况
 *
 * 例如 #0066b1 的 Y ≈ 0.12677，换算后 T ≈ 42.27。反过来，T50 只需要约 18.4% 的相对亮度，
 * 并不需要一半的光。计算 WCAG 对比度时，须先用 luminance 把 T 换回 Y。
 */
#let luminance(tone) = if tone <= 8 { tone * 27 / 24389 } else { calc.pow((tone + 16) / 116, 3) }
#let lightness(y) = if y <= 216 / 24389 { y * 24389 / 27 } else { 116 * calc.root(y, 3) - 16 }

/*
 * 即使还原了线性分量，也不能取三通道的算术平均：绿光对亮度贡献最大，蓝光最小。
 * 纯绿和纯蓝的最大通道值都是 255，看起来却不一样亮。以 #0066b1 为例：
 *
 *   (R, G, B) ≈ (0, 0.13287, 0.43966)
 *   Y         = 0.2126 R + 0.7152 G + 0.0722 B ≈ 0.12677
 */
#let relative-y((r, g, b)) = 0.2126 * r + 0.7152 * g + 0.0722 * b

#let srgb-channels(c) = rgb(c).components(alpha: false).map(v => int(calc.round(float(v) * 255)))

/*
 * 输出时把线性分量 x 限制在 [0, 1]，再做与 linear-rgb 相反的 sRGB 编码，最后取整：
 *
 *   v = 12.92 × x                    当 x ≤ 0.0031308
 *     = 1.055 × x^(1/2.4) − 0.055    其余情况
 *   8 位通道值 = round(255 × v)
 *
 * 对于 #0066b1 的默认浅色主色 T40，solve 求得的线性 RGB 约为 (0.04000, 0.11783, 0.27344)，
 * 三个通道编码后为 (56, 96, 143)，即 #38608f。
 */
#let rgb8-from-linear(linear) = rgb(..linear.map(v => {
  v = calc.clamp(v, 0, 1)
  let channel = if v <= 0.0031308 { 12.92 * v } else { 1.055 * calc.pow(v, 1 / 2.4) - 0.055 }
  int(calc.round(channel * 255))
}))

/*
 * 与 MCU 一致，从 8 位 sRGB 计算线性分量，避免颜色空间往返引入额外舍入。
 * sRGB 给暗部留了更多编码空间，通道数字和光强不成正比，不能直接平均编码值来估计亮度。
 * 每个通道先除以 255 得到 v，再还原光强。以 #0066b1 为例，绿色编码为满值的 40%，
 * 线性分量却只有约 13.3%。以下中间值为近似值，实际计算不提前舍入。
 *
 *   linear(v) = v / 12.92                    当 v ≤ 0.040449936
 *             = ((v + 0.055) / 1.055)^2.4    其余情况
 *
 *   8 位 sRGB      = (0, 102, 177)
 *   编码值 / 255   ≈ (0, 0.40000, 0.69412)
 *   线性 (R, G, B) ≈ (0, 0.13287, 0.43966)
 */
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
  (
    500 * (f(x / 95.047) - fy),
    200 * (fy - f(z / 108.883))
  )
}
