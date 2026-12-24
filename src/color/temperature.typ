/*
 * SPDX-License-Identifier: Apache-2.0
 * 依据 Material Color Utilities 0.4.0：temperature/temperature_cache.js 与
 * dislike/dislike_analyzer.js（Copyright 2023 Google LLC，Apache-2.0）。
 */
#import "conversion.typ": lab-axes
#import "hct.typ": describe, from-hct

#let fix-disliked(hct) = {
  let h = calc.round(hct.hue)
  if 90 <= h and h <= 111 and calc.round(hct.chroma) > 16 and calc.round(hct.tone) < 65 {
    // 深黄绿色提亮至 T70，重新读取色域映射后的实际 HCT。
    describe(from-hct(hct.hue, hct.chroma, 70))
  } else { hct }
}

/*
 * Ou、Woodcock 与 Wright 的模型估计视觉冷暖分数，不是开尔文色温。
 * lab-axes 给出 D65 白点下的 CIELAB 色度轴 a*、b*，这里不用 CAM16 的色相和彩度。
 *
 *   C_lab    = √(a*² + b*²)
 *   h_lab    = 向量 (a*, b*) 的方向角
 *   冷暖分数 = −0.5 + 0.02 × C_lab^1.07 × cos(h_lab − 50°)
 *
 * 余弦衡量颜色偏向 50° 的暖色方向，还是偏向相反的冷色方向。彩度越大，这种偏向越明显。
 */
#let raw-temperature(color) = {
  let (a, b) = lab-axes(color)
  let h      = calc.atan2(a, b)
  -0.5 + 0.02 * calc.pow(calc.norm(a, b), 1.07) * calc.cos(h - 50deg)
}

#let hue-index(h) = int(calc.round(h))

#let arc-contains(h, start, end) = {
  if start < end { start <= h and h <= end } else { start <= h or h <= end }
}

/*
 * fidelity 以最冷、最暖样本为端点，将色相环分成两段。在与种子色相对的那段弧上，
 * 找相对冷暖值最接近目标的样本；并列时保留扫描到的第一个。补色不一定是色相加 180°。
 *
 *   相对冷暖值 = (冷暖分数 − cold) / (warm − cold)
 *   目标值     = 1 − 种子色的相对冷暖值
 */
#let complement(source, colors, temps, input-temp, cold, warm) = {
  let answer = hue-index(source.hue)
  if cold == warm { return answer }

  // 温度稳定排序后，最冷取第一个，最暖取最后一个（原色排在色环样本之后）。
  let cold-index = temps.position(t => t == cold)
  let lo = if cold-index == none { source.hue } else { describe(colors.at(cold-index)).hue }
  let hi = if input-temp == warm {
    source.hue
  } else {
    describe(colors.at(360 - temps.rev().position(t => t == warm))).hue
  }

  let (start, end) = if arc-contains(source.hue, lo, hi) { (hi, lo) } else { (lo, hi) }
  let span   = warm - cold
  let target = 1 - (input-temp - cold) / span
  let best   = 1000
  for step in range(361) {
    let h = calc.rem-euclid(start + step, 360)
    if arc-contains(h, start, end) {
      let i   = hue-index(h)
      let err = calc.abs(target - (temps.at(i) - cold) / span)
      if err < best {
        best   = err
        answer = i
      }
    }
  }
  answer
}

/*
 * content 只取 analogous(3, 6) 的顺时针第一个邻色。沿色相环累加相邻样本的相对冷暖差
 * 的绝对值，首次达到约一圈总变化量的 1/6 时取样，所以邻色不一定是色相加 60°。
 */
#let analogue(source, temps, cold, warm) = {
  let start    = hue-index(source.hue)
  let relative = if cold == warm { temps.map(_ => 0.5) } else { temps.map(t => (t - cold) / (warm - cold)) }
  let at(step) = relative.at(calc.rem-euclid(start + step, 360))
  let steps    = range(1, 361).map(i => calc.abs(at(i) - at(i - 1)))

  // MCU 计算总温差时不计回到起点的最后一段，但寻找邻色时仍扫描该段。
  let target = steps.slice(0, -1).sum() / 6
  let total  = 0.0
  for (i, step) in steps.enumerate() {
    total += step
    if total >= target { return calc.rem-euclid(start + i + 1, 360) }
  }
  calc.rem-euclid(start, 360)
}

/*
 * 默认的 2021 版 tonal-spot 直接把色相加 60°，只有 fidelity 和 content 按冷暖选第三色。
 * 固定种子色的目标彩度和色调，沿色相环每隔 1° 用 from-hct 取一个可显示的样本。
 * 用 raw-temperature 评分，把最冷和最暖分别归一到 0 和 1。以 #0066b1 为例：
 *
 *   fidelity   complement   补色   橙色 #9f4d00
 *   content    analogue     邻色   紫色 #874b9e
 *
 * 这两个样本只用来确定第三色板的色相和彩度，并不是最终的 theme.light.tertiary。
 */
#let temperature-tertiary(source, fidelity) = {
  // 保留 360 号样本，让 359.5° 以上的色相可以直接四舍五入到该格。
  let ring       = range(360).map(h => from-hct(h, source.chroma, source.tone))
  let colors     = ring + (ring.first(),)
  let temps      = colors.map(raw-temperature)
  let input-temp = raw-temperature(source.color)
  let cold       = calc.min(input-temp, ..temps)
  let warm       = calc.max(input-temp, ..temps)

  let index = if fidelity {
    complement(source, colors, temps, input-temp, cold, warm)
  } else {
    analogue(source, temps, cold, warm)
  }
  fix-disliked(describe(colors.at(index)))
}
