// SPDX-License-Identifier: Apache-2.0
// Copyright 2022, 2023, 2025 Google LLC
// 改编自 Material Color Utilities 0.4.0：dynamiccolor/color_spec_2021.js（2025）、
// dynamiccolor/dynamic_color.js（2022）；色调修正复用 dislike/dislike_analyzer.js（2023）的移植。
#import "contrast.typ": curve, adjust, foreground
#import "../color/hct.typ": describe, from-hct
#import "../color/temperature.typ": fix-disliked
#import "../palettes.typ": paint

// 从容器的默认色调向色域内部逐级搜索，达到目标彩度或越过峰值时停止。
#let secondary-tone(palette, tone, dark) = {
  let (hue, chroma) = palette
  let step = if dark { 1 } else { -1 }
  let closest = describe(from-hct(hue, chroma, tone)).chroma
  let peak = closest
  while closest < chroma and 0 < tone and tone < 100 {
    tone += step
    let candidate = describe(from-hct(hue, chroma, tone)).chroma
    if candidate < peak or calc.abs(candidate - chroma) < 0.4 { break }
    if calc.abs(candidate - chroma) < calc.abs(closest - chroma) { closest = candidate }
    peak = calc.max(peak, candidate)
  }
  tone
}

#let roles(source, palettes, variant, dark, contrast) = {
  let pick(light, night) = if dark { night } else { light }
  let ramp = curve.with(contrast)
  let on = adjust.with(contrast)
  let fidelity = variant in ("fidelity", "content")
  let mono = variant == "monochrome"

  let surface-tone = pick(98, 6)
  let dim = pick(ramp(87, 87, 80, 75), 6)
  let bright = pick(98, ramp(24, 24, 29, 34))
  let highest = pick(dim, bright) // 各强调色共同参考的表面，非 surface 本身。
  let inverse = pick(20, 90)
  let ink = pick(10, 90)

  let accent-ratio = ramp(3, 4.5, 7, 7)
  let container-ratio = ramp(1, 1, 3, 4.5)
  let text-ratio = ramp(4.5, 7, 11, 21)
  let muted-ratio = ramp(3, 4.5, 7, 11)

  // 先分别校正对比度，再确保两者相差至少 10 色调，并避开 [50, 60)。
  let pair(near, far, near-ratio, far-ratio, together: false) = {
    let dir = pick(-1, 1)
    let clamp(t) = calc.clamp(t, 0, 100)
    let awkward(t) = 50 <= t and t < 60
    near = on(near, highest, near-ratio)
    far = on(far, highest, far-ratio)
    if (far - near) * dir < 10 {
      far = clamp(near + 10 * dir)
      if (far - near) * dir < 10 { near = clamp(far - 10 * dir) }
    }
    if awkward(near) or (together and awkward(far)) {
      near = pick(49, 60)
      far = pick(calc.min(far, near - 10), calc.max(far, near + 10))
    } else if awkward(far) {
      far = pick(49, 60)
    }
    (near, far)
  }

  let roles = (:)
  let standard = (pick(40, 80), pick(100, 20), pick(90, 30), pick(30, 90))
  // 顺序：强调色、其前景、容器、容器前景。
  let mono-tones = (
    primary: (pick(0, 100), pick(90, 10), pick(25, 85), pick(100, 0)),
    secondary: (pick(40, 80), pick(100, 10), pick(85, 30), pick(10, 90)),
    tertiary: (pick(25, 90), pick(90, 10), pick(49, 60), pick(100, 0)),
    error: (pick(40, 80), pick(100, 20), pick(90, 30), pick(10, 90)),
  )
  for name in ("primary", "secondary", "tertiary", "error") {
    let palette = palettes.at(name)
    let (accent, on-accent, container, on-container) = if mono { mono-tones.at(name) } else { standard }
    if fidelity and name != "error" {
      container = if name == "primary" { source.tone }
        else if name == "secondary" { secondary-tone(palette, container, dark) }
        else { fix-disliked(describe(paint(palette, source.tone))).tone }
      // Fidelity/Content 的容器前景以未做对比度和色调差修正的容器色调为起点。
      on-container = foreground(container, 4.5)
    }
    (container, accent) = pair(container, accent, container-ratio, accent-ratio)
    roles.insert(name, paint(palette, accent))
    roles.insert("on-" + name, paint(palette, on(on-accent, accent, text-ratio)))
    roles.insert(name + "-container", paint(palette, container))
    roles.insert("on-" + name + "-container", paint(palette, on(on-container, container, muted-ratio)))

    if name != "error" {
      let (fixed, fixed-dim, on-fixed, on-fixed-variant) = if not mono { (90, 80, 10, 30) }
        else if name == "secondary" { (80, 70, 10, 25) }
        else { (40, 30, 100, 90) }
      // fixed 始终比 fixed-dim 亮，因此两者在深色模式下交换远近。
      let (near, far) = pair(pick(fixed, fixed-dim), pick(fixed-dim, fixed), container-ratio, container-ratio, together: true)
      (fixed, fixed-dim) = (pick(near, far), pick(far, near))
      roles.insert(name + "-fixed", paint(palette, fixed))
      roles.insert(name + "-fixed-dim", paint(palette, fixed-dim))
      roles.insert("on-" + name + "-fixed", paint(palette, on(on-fixed, fixed-dim, text-ratio, second: fixed)))
      roles.insert("on-" + name + "-fixed-variant", paint(palette, on(on-fixed-variant, fixed-dim, muted-ratio, second: fixed)))
    }
  }

  let neutral(tone) = paint(palettes.neutral, tone)
  let neutral-variant(tone) = paint(palettes.neutral-variant, tone)
  roles + (
    inverse-primary: paint(palettes.primary, on(pick(80, 40), inverse, accent-ratio)),
    background: neutral(surface-tone),
    on-background: neutral(on(ink, surface-tone, ramp(3, 3, 4.5, 7))),
    surface: neutral(surface-tone),
    on-surface: neutral(on(ink, highest, text-ratio)),
    surface-tint: paint(palettes.primary, pick(40, 80)),
    surface-dim: neutral(dim),
    surface-bright: neutral(bright),
    surface-container-lowest: neutral(pick(100, ramp(4, 4, 2, 0))),
    surface-container-low: neutral(pick(ramp(96, 96, 96, 95), ramp(10, 10, 11, 12))),
    surface-container: neutral(pick(ramp(94, 94, 92, 90), ramp(12, 12, 16, 20))),
    surface-container-high: neutral(pick(ramp(92, 92, 88, 85), ramp(17, 17, 21, 25))),
    surface-container-highest: neutral(pick(ramp(90, 90, 84, 80), ramp(22, 22, 26, 30))),
    surface-variant: neutral-variant(pick(90, 30)),
    on-surface-variant: neutral-variant(on(pick(30, 80), highest, muted-ratio)),
    inverse-surface: neutral(inverse),
    inverse-on-surface: neutral(on(pick(95, 20), inverse, text-ratio)),
    outline: neutral-variant(on(pick(50, 60), highest, ramp(1.5, 3, 4.5, 7))),
    outline-variant: neutral-variant(on(pick(80, 30), highest, container-ratio)),
    shadow: neutral(0),
    scrim: neutral(0),
  )
}
