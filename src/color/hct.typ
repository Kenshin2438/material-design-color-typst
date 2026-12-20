// SPDX-License-Identifier: Apache-2.0
// Copyright 2021 Google LLC
// 改编自 Material Color Utilities 的 hct/cam16.js 与 hct/hct_solver.js。
// HCT 的色相、彩度来自 CAM16，色调是 CIE L*。下文线性 sRGB 和亮度 Y 均归一到 0–1。
// CAM16 公式见 https://arxiv.org/html/1802.06067v2#A1；采用 Material 默认观测条件：
// D65 白点、200 lux、背景 L*=50、普通环绕。正向转换按上游顺序分别应用 XYZ 和 CAT16 矩阵。
#import "conversion.typ": luminance, lightness, relative-y, linear-rgb, xyz-d65, rgb8-from-linear

#let transform(matrix, (r, g, b)) = matrix.map(((x, y, z)) => x * r + y * g + z * b)

#let cat16-matrix = (
  (0.401288, 0.650173, -0.051461),
  (-0.250268, 1.204414, 0.045854),
  (-0.002079, 0.048952, 0.953127),
)
#let viewing = (
  n: 0.18418651851244416,
  aw: 29.980997194447333,
  nbb: 1.0169191804458755,
  c: 0.69,
  z: 1.909169568483652,
  rgb-d: (1.02117770275752, 0.9863077294280124, 0.9339605082802299),
  fl: 0.3884814537800353,
)
#let chroma-factor = calc.pow(1.64 - calc.pow(0.29, viewing.n), 0.73)

#let response(linear) = {
  let cones = transform(cat16-matrix, xyz-d65(linear))
  let (l, m, s) = range(3).map(i => {
    let v = viewing.rgb-d.at(i) * cones.at(i)
    let t = calc.pow(viewing.fl * calc.abs(v) / 100, 0.42)
    if v < 0 { -400 * t / (27.13 + t) } else { 400 * t / (27.13 + t) }
  })
  ((11 * l - 12 * m + s) / 11, (l + m - 2 * s) / 9,
    (40 * l + 20 * m + s) / 20, (20 * l + 20 * m + 21 * s) / 20)
}

#let hue(linear) = {
  let (a, b, ..) = response(linear)
  calc.atan2(a, b)
}

// 色板选择需要种子色的实际彩度和明度，不能把输入当作固定 T40 的主色。
#let describe(c) = {
  let linear = linear-rgb(c)
  let (a, b, p2, u) = response(linear)
  let h = calc.rem-euclid(calc.atan2(a, b) / 1deg, 360)
  let hue-prime = if h < 20.14 { h + 360 } else { h }
  let e = 0.25 * (calc.cos(hue-prime * 1deg + 2rad) + 3.8)
  let t = (50000 / 13) * e * viewing.nbb * calc.sqrt(a * a + b * b) / (u + 0.305)
  let j = 100 * calc.pow(p2 * viewing.nbb / viewing.aw, viewing.c * viewing.z)
  let alpha = calc.pow(t, 0.9) * chroma-factor
  (
    hue: h, chroma: alpha * calc.sqrt(j / 100),
    tone: lightness(relative-y(linear)), color: c,
  )
}

// 固定色相和彩度，迭代 CAM16 明度 J，使线性 RGB 的亮度接近目标 Y。
// 目标不在 sRGB 色域内时返回 none，不能逐通道裁切，否则会改变色相和色调。
#let solve(h, chroma, y) = {
  let (x, z) = (calc.cos(h), calc.sin(h))
  let p1 = 0.25 * (calc.cos(h + 2rad) + 3.8) * (50000 / 13) * viewing.nbb
  let inverse-chroma-factor = 1 / chroma-factor
  let j = 1.1 * calc.sqrt(y)
  for step in range(5) {
    let t = calc.pow(chroma / calc.sqrt(j) * inverse-chroma-factor, 1 / 0.9)
    let p2 = viewing.aw * calc.pow(j, 1 / viewing.c / viewing.z) / viewing.nbb
    let radius = 23 * (p2 + 0.305) * t / (23 * p1 + 11 * t * x + 108 * t * z)
    let (a, b) = (radius * x, radius * z)
    let cones = (
      (460 * p2 + 451 * a + 288 * b) / 1403,
      (460 * p2 - 891 * a - 261 * b) / 1403,
      (460 * p2 - 220 * a - 6300 * b) / 1403,
    )
    if calc.min(..cones) < 0 or calc.max(..cones) >= 400 { return none }
    let linear = transform((
      (13.732198709594231, -11.004251190754821, -0.07278681089101213),
      (-2.71815969077903, 5.596580465940733, -0.3246047482791194),
      (0.019622899599665666, -0.5717381453884401, 3.087233197812385),
    ), cones.map(v => calc.pow(27.13 * v / (400 - v), 1 / 0.42)))
    if calc.min(..linear) < 0 { return none }
    let actual = relative-y(linear)
    if actual <= 0 { return none }
    if calc.abs(actual - y) < 0.00002 or step == 4 {
      if calc.max(..linear) > 1.0001 { return none }
      return linear
    }
    // 局部以 Y ∝ J² 估算导数。
    j *= (1 + y / actual) / 2
  }
}

// 等亮度平面与 RGB 立方体的交线是一个多边形。以目标色相为起点环排顶点，
// 首尾点夹住目标色相，在这条边上二分即可找到该色调下可用的最大彩度。
#let boundary(h, y) = {
  let vertices = ()
  for (a, b) in ((0, 0), (0, 1), (1, 0), (1, 1)) {
    vertices += (
      ((y - 0.7152 * a - 0.0722 * b) / 0.2126, a, b),
      (a, (y - 0.2126 * a - 0.0722 * b) / 0.7152, b),
      (a, b, (y - 0.2126 * a - 0.7152 * b) / 0.0722),
    )
  }
  let ring = vertices.filter(p => calc.min(..p) >= 0 and calc.max(..p) <= 1)
    .sorted(key: p => calc.rem-euclid((hue(p) - h) / 1rad, calc.tau))
  let (lo, hi) = (ring.last(), ring.first())
  // 接近白点时，多边形不一定环绕无彩色轴。若目标在缺失的半圈内，取边界端点。
  if calc.sin(hue(hi) - hue(lo)) < 0 { return lo }
  for _ in range(22) {
    let mid = range(3).map(i => (lo.at(i) + hi.at(i)) / 2)
    if calc.sin(hue(mid) - h) < 0 { lo = mid } else { hi = mid }
  }
  lo
}

#let from-hct(h, chroma, tone) = {
  let y = luminance(tone)
  let linear = if chroma < 0.0001 or tone < 0.0001 or tone > 99.9999 {
    (y, y, y)
  } else {
    let angle = h * 1deg
    let target = solve(angle, chroma, y)
    if target == none { boundary(angle, y) } else { target }
  }
  // 求解允许少量浮点误差，输出时按 sRGB 传递函数量化并限制通道范围。
  rgb8-from-linear(linear)
}
