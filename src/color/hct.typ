// HCT 的色相、彩度来自 CAM16，色调是 CIE L*。下文线性 sRGB 和亮度 Y 均归一到 0–1。
// CAM16 公式见 https://arxiv.org/html/1802.06067v2#A1；采用 Material 默认观测条件：
// D65 白点、200 lux、背景 L*=50、普通环绕。两组矩阵合并了 sRGB ↔ XYZ、CAT16 和色适应。
#import "conversion.typ": luminance, lightness, relative-y, linear-rgb, rgb8

#let transform(matrix, (r, g, b)) = matrix.map(((x, y, z)) => x * r + y * g + z * b)

#let response(linear) = {
  let (l, m, s) = transform((
    (0.12008335687845, 0.23896944921709, 0.02795742885861),
    (0.05891086651376, 0.29785502573439, 0.03270666104008),
    (0.01014669249164, 0.05364214359187, 0.32979401770712),
  ), linear).map(v => {
    let t = calc.pow(v, 0.42)
    400 * t / (27.13 + t)
  })
  ((11 * l - 12 * m + s) / 11, (l + m - 2 * s) / 9, 2 * l + m + 0.05 * s, l + m + 1.05 * s)
}

#let hue(linear) = {
  let (a, b, ..) = response(linear)
  calc.atan2(a, b)
}

// 色板选择需要种子色的实际彩度和明度，不能把输入当作固定 T40 的主色。
#let describe(c) = {
  let linear = linear-rgb(c)
  let (a, b, p2, u) = response(linear)
  let h = calc.atan2(a, b)
  let t = 977.80690427488 * (calc.cos(h + 2rad) + 3.8) * calc.norm(a, b) / (u + 0.305)
  let j = calc.pow(p2 / 29.482182823321, 1.31732700225372)
  (
    hue: calc.rem-euclid(h / 1deg, 360),
    chroma: 0.88345256704086 * calc.pow(t, 0.9) * calc.sqrt(j),
    tone: lightness(relative-y(linear)), color: c,
  )
}

// 固定色相和彩度，迭代 CAM16 明度 J，使线性 RGB 的亮度接近目标 Y。
// 目标不在 sRGB 色域内时返回 none，不能逐通道裁切，否则会改变色相和色调。
#let solve(h, chroma, y) = {
  let (x, z) = (calc.cos(h), calc.sin(h))
  let p1 = 977.80690427488 * (calc.cos(h + 2rad) + 3.8)
  let j = 1.1 * calc.sqrt(y)
  for step in range(5) {
    // 标准观测条件下预先算出 (1.64 − 0.29^n)^0.73、Aw/Nbb 和 1/(c·z)。
    let t = calc.pow(chroma / (0.88345256704086 * calc.sqrt(j)), 1 / 0.9)
    let p2 = 29.482182823321 * calc.pow(j, 0.75911296002372)
    let radius = (p2 + 0.305) * t / (p1 + t * (11 * x + 108 * z) / 23)
    let (a, b) = (radius * x, radius * z)
    let cones = (
      (460 * p2 + 451 * a + 288 * b) / 1403,
      (460 * p2 - 891 * a - 261 * b) / 1403,
      (460 * p2 - 220 * a - 6300 * b) / 1403,
    )
    if calc.min(..cones) < 0 or calc.max(..cones) >= 400 { return none }
    let linear = transform((
      (13.732198709594, -11.004251190755, -0.072786810891),
      (-2.718159690779, 5.596580465941, -0.324604748279),
      (0.019622899600, -0.571738145388, 3.087233197812),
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
  // 求解允许少量浮点误差，构造颜色前再将通道限制在 0%–100%。
  let channels = linear.map(x => calc.clamp(x, 0, 1) * 100%)
  rgb8(color.linear-rgb(..channels))
}
