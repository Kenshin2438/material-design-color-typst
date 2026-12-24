/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright 2021 Google LLC
 * 改编自 Material Color Utilities 的 hct/cam16.js 与 hct/hct_solver.js。
 * HCT 的色相、彩度来自 CAM16，色调是 CIE L*。下文线性 sRGB 和亮度 Y 均归一到 0–1。
 * CAM16 公式见 https://arxiv.org/html/1802.06067v2#A1；采用 Material 默认观测条件：
 * D65 白点、200 lux、背景 L*=50、普通环绕。正向转换按上游顺序分别应用 XYZ 和 CAT16 矩阵。
 */
#import "conversion.typ": luminance, lightness, relative-y, linear-rgb, xyz-d65, rgb8-from-linear

#let transform(matrix, (r, g, b)) = matrix.map(((x, y, z)) => x * r + y * g + z * b)

#let cat16-matrix = (
  ( 0.401288, 0.650173, -0.051461),
  (-0.250268, 1.204414,  0.045854),
  (-0.002079, 0.048952,  0.953127),
)

#let viewing = (
  n:     0.18418651851244416,
  aw:    29.980997194447333,
  nbb:   1.0169191804458755,
  c:     0.69,
  z:     1.909169568483652,
  rgb-d: (1.02117770275752, 0.9863077294280124, 0.9339605082802299),
  fl:    0.3884814537800353,
)

#let chroma-factor = calc.pow(1.64 - calc.pow(0.29, viewing.n), 0.73)

/*
 * T 只描述明暗。要区分同样亮的蓝色和橙色，CAM16 还模拟给定观察环境下的视觉响应。
 * 先做两次坐标变换，每个输出分量都是输入分量的加权和。以 #0066b1 为例：
 *
 *   变换           中间值                      含义
 *   xyz-d65        (12.688, 12.677, 43.366)    线性 sRGB → XYZ，白色的 Y 为 100
 *   cat16-matrix   (11.102, 14.082, 41.927)    XYZ → 模拟三类视觉响应的坐标
 *
 * 因此 XYZ 的第二项是相对亮度 0.12677 的 100 倍。viewing 给出白点、照明和背景条件。
 * 每个通道先按白点适应系数修正，再压缩响应大小并恢复符号，得到 l、m、s：
 *
 *   v    = rgb-d[i] × cones[i]
 *   t    = (fl × |v| / 100)^0.42
 *   响应 = sign(v) × 400t / (27.13 + t)
 *
 * t 越大，响应的绝对值越接近 400，同样的增量影响越小，模拟强刺激下响应增长变慢的现象。
 * 取三个响应的差异得到两条颜色轴；若三个响应相等，两条轴都为零。
 *
 *   a = (11l − 12m + s) / 11 ≈ −0.13755
 *   b = (l + m − 2s) / 9     ≈ −0.54872
 */
#let response(linear) = {
  let cones     = transform(cat16-matrix, xyz-d65(linear))
  let (l, m, s) = range(3).map(i => {
    let v = viewing.rgb-d.at(i) * cones.at(i)
    let t = calc.pow(viewing.fl * calc.abs(v) / 100, 0.42)
    if v < 0 { -400 * t / (27.13 + t) } else { 400 * t / (27.13 + t) }
  })
  (
    (11 * l - 12 * m + s) / 11,
    (l + m - 2 * s) / 9,
    (40 * l + 20 * m + s) / 20,
    (20 * l + 20 * m + 21 * s) / 20
  )
}

#let hue(linear) = {
  let (a, b, ..) = response(linear)
  calc.atan2(a, b)
}

/*
 * 色板选择需要测量种子色，不能把输入当作固定 T40 的主色。从原点指向 (a, b) 的向量，
 * 方向给出色相 H。长度 r 只提供彩度的线索：色相、明暗和观察条件都会影响感受到的彩度。
 * 对 #0066b1，沿用 response 得到的两条颜色轴和另外两个响应加权和 p2、u：
 *
 *   H = atan2(a, b) 归一到 [0°, 360°)           ≈ 255.93°
 *   r = √(a² + b²)
 *   t = (50000 / 13) × e × nbb × r / (u + 0.305)
 *   J = 100 × (p2 × nbb / aw)^(c × z)           ≈ 32.21
 *   α = t^0.9 × chroma-factor                   ≈ 90.61
 *   C = α × √(J / 100)                          ≈ 51.42
 *   T = lightness(relative-y(linear))            ≈ 42.27
 *
 * e 按色相修正距离，nbb、aw、c、z 来自 viewing。这里的小写 t 是中间量，J 是 CAM16 明度，
 * 两者都不是 HCT 色调 T。HCT 取 CAM16 的 H、C，另用相对亮度独立计算 T。
 */
#let describe(c) = {
  let linear        = linear-rgb(c)
  let (a, b, p2, u) = response(linear)

  let h         = calc.rem-euclid(calc.atan2(a, b) / 1deg, 360)
  let hue-prime = if h < 20.14 { h + 360 } else { h }
  let e         = 0.25 * (calc.cos(hue-prime * 1deg + 2rad) + 3.8)
  let t         = (50000 / 13) * e * viewing.nbb * calc.sqrt(a * a + b * b) / (u + 0.305)
  let j         = 100 * calc.pow(p2 * viewing.nbb / viewing.aw, viewing.c * viewing.z)
  let alpha     = calc.pow(t, 0.9) * chroma-factor

  (
    hue:    h,
    chroma: alpha * calc.sqrt(j / 100),
    tone:   lightness(relative-y(linear)),
    color:  c,
  )
}

/*
 * from-hct 能从 T 直接求出目标亮度 Y，但反算 CAM16 需要 H、C、J。哪个 J 会产生这个 Y？
 * 固定 H、C，用归一化的 j = J / 100 反算一组线性 RGB，测出实际亮度，再修正猜测：
 *
 *   初值       j = 1.1 × √Y目标
 *   局部近似   Y ≈ k × j²，故 dY/dj ≈ 2Y / j
 *   按斜率修正 j新 ≈ j + (Y目标 − Y实际) / (2Y实际 / j)
 *                  ≈ j × (1 + Y目标 / Y实际) / 2
 *
 * 太暗就增大 j，太亮就减小。平方关系只是局部近似，不是从 T 换算 J 的精确公式。
 * 最多尝试 5 次。#0066b1 的默认浅色主色 T40 对应 Y ≈ 0.11251，求得线性 RGB 约为
 * (0.04000, 0.11783, 0.27344)，经 rgb8-from-linear 编码为 #38608f。
 * 目标超出 sRGB 色域时返回 none，交给 boundary，而不是逐通道裁切后改变色相和色调。
 */
#let solve(h, chroma, y) = {
  let (x, z) = (calc.cos(h), calc.sin(h))
  let p1     = 0.25 * (calc.cos(h + 2rad) + 3.8) * (50000 / 13) * viewing.nbb
  let inverse-chroma-factor = 1 / chroma-factor

  let j = 1.1 * calc.sqrt(y)
  for step in range(5) {
    let t      = calc.pow(chroma / calc.sqrt(j) * inverse-chroma-factor, 1 / 0.9)
    let p2     = viewing.aw * calc.pow(j, 1 / viewing.c / viewing.z) / viewing.nbb
    let radius = 23 * (p2 + 0.305) * t / (23 * p1 + 11 * t * x + 108 * t * z)
    let (a, b) = (radius * x, radius * z)

    let cones = (
      (460 * p2 + 451 * a +  288 * b) / 1403,
      (460 * p2 - 891 * a -  261 * b) / 1403,
      (460 * p2 - 220 * a - 6300 * b) / 1403,
    )
    if calc.min(..cones) < 0 or calc.max(..cones) >= 400 { return none }

    let linear = transform(
      (
        (  13.732198709594231, -11.004251190754821, -0.07278681089101213),
        (   -2.71815969077903,   5.596580465940733,  -0.3246047482791194),
        (0.019622899599665666, -0.5717381453884401,    3.087233197812385),
      ),
      cones.map(v => calc.pow(27.13 * v / (400 - v), 1 / 0.42))
    )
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

/*
 * 把 #0066b1 的默认主色板调亮到容器的 T90 时，蓝通道先达到上限。再提亮只能增加红、绿，
 * 颜色就更接近白色。solve 无法同时满足 H ≈ 255.93°、C = 36、T = 90，返回 none。
 *
 * 线性 R、G、B 都在 [0, 1]，可显示的颜色组成一个立方体。固定 T90 就是固定亮度：
 *
 *   0.2126 R + 0.7152 G + 0.0722 B = Y ≈ 0.76303
 *
 * 这个平面切过立方体，截面是一个多边形。固定两个通道为 0 或 1，反求第三个通道，
 * 保留合法交点作为顶点。以目标色相为起点环排顶点，在首尾点夹住目标色相的边上二分 22 次，
 * 优先保住明暗与色相，取该方向上能达到的最大彩度。极接近白色时，若截面缺少目标色相，
 * 则直接返回一个边界端点。
 *
 *   线性 RGB ≈ (0.64777, 0.77338, 1.00000)
 *   编码结果 = #d2e4ff
 *   实测 HCT ≈ (254.68°, 20.39, 90.05)
 *
 * 彩度从 36 降到约 20，主要是色域限制；色相和色调的小偏差来自最后的 8 位取整。
 */
#let boundary(h, y) = {
  let vertices = ()
  for (a, b) in ((0, 0), (0, 1), (1, 0), (1, 1)) {
    vertices += (
      ((y - 0.7152 * a - 0.0722 * b) / 0.2126, a, b),
      (a, (y - 0.2126 * a - 0.0722 * b) / 0.7152, b),
      (a, b, (y - 0.2126 * a - 0.7152 * b) / 0.0722),
    )
  }
  let ring = vertices
    .filter(p => calc.min(..p) >= 0 and calc.max(..p) <= 1)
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
    let angle  = h * 1deg
    let target = solve(angle, chroma, y)
    if target == none { boundary(angle, y) } else { target }
  }
  // 求解允许少量浮点误差，输出时按 sRGB 传递函数量化并限制通道范围。
  rgb8-from-linear(linear)
}
