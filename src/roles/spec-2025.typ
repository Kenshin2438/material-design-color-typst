/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright 2022, 2025 Google LLC
 * Material 3 Expressive（2025，phone）。由 Google Material Color Utilities 0.4.0
 * 的 color_spec_2025、dynamic_color 规则改写为按色组求值的 Typst 实现，见 NOTICE。
 */
#import "../color/hct.typ": from-hct, describe
#import "../palettes.typ": is-yellow
#import "contrast.typ": adjust, foreground, curve

// 从亮端或暗端寻找第一个达到目标彩度的色调。若色域不足，取实际彩度最高者。
#let edge(p, from-dark: false) = {
  let best   = -1
  let result = 0
  for i in range(101) {
    let tone   = if from-dark { i } else { 100 - i }
    let chroma = describe(from-hct(p.hue, p.chroma, tone)).chroma
    if chroma > best {
      best   = chroma
      result = tone
      if best >= p.chroma { break }
    }
  }
  result
}

#let cyan(p) = p.hue >= 170 and p.hue < 207
#let color-at(p, tone, scale: 1) = from-hct(p.hue, p.chroma * scale, tone)

// 标准对比度决定整条曲线。负对比度沿用标准目标，但会主动把对比度降到目标值。
#let target(level, ratio) = {
  let (medium, high) = (
    "1.5": (  3, 5.5),
    "3":   (4.5,   7),
    "4.5": (  7,  11),
    "6":   (  7,  11),
    "7":   ( 11,  21),
    "9":   ( 11,  21),
    "11":  ( 21,  21)
  ).at(str(ratio))
  curve(level, ratio, ratio, medium, high)
}

/*
 * 依次列出 surface、对比度参照面（浅色 dim / 深色 bright）、low、container、high、highest；
 * 各层彩度倍率与色调独立，不能直接把 neutral-variant 当作容器底色。
 */
#let surfaces(p, variant, dark, level) = {
  let warm  = is-yellow(p.hue)
  let vivid = variant == "vibrant"

  let (base, highest, low, middle, high, top) = if dark {
    ( 4, 18,  6,  9, 12, 15)
  } else if warm {
    (99, 90, 98, 96, 94, 92)
  } else if vivid {
    (97, 85, 95, 92, 90, 88)
  } else {
    (98, 87, 96, 94, 92, 90)
  }

  let (peak-c, low-c, mid-c, high-c, top-c, ink-c) = (
    neutral:    ( 2.5,  1.3,  1.6,  1.9,  2.2, 2.2),
    tonal-spot: ( 1.7, 1.25,  1.4,  1.5,  1.7, 1.7),
    vibrant:    (1.36, 1.08, 1.15, 1.22, 1.29,   1),
    expressive: if warm {
      ( 2.7,  1.3, 1.6, 1.95, 2.3, if dark { 3 } else { 2.3 })
    } else {
      (1.75, 1.15, 1.3, 1.45, 1.6, 1.6)
    },
  ).at(variant)

  let paper   = color-at(p, base)
  let peak    = color-at(p, highest, scale: peak-c)
  let inverse = if dark { 98 } else { 4 }

  let ink(ratio, initial: highest) = color-at(
    p,
    adjust(level, initial, highest, target(level, ratio)),
    scale: ink-c
  )
  let text = ink(
    if dark { 11 } else { 9 },
    initial: if vivid {
      edge(p + (chroma: p.chroma * 1.1))
    } else {
      highest
    }
  )
  let upper = color-at(p, top, scale: top-c)

  let roles = (
    surface:       paper,
    background:    paper,
    on-surface:    text,
    on-background: text,

    surface-dim:    if dark { paper } else { peak },
    surface-bright: if dark { peak } else { paper },

    surface-container-lowest:  color-at(p, if dark { 0 } else { 100 }),
    surface-container-low:     color-at(p, low,    scale: low-c),
    surface-container:         color-at(p, middle, scale: mid-c),
    surface-container-high:    color-at(p, high,   scale: high-c),
    surface-container-highest: upper,

    surface-variant:    upper,
    on-surface-variant: ink(if dark { 6 } else { 4.5 }),

    outline:         ink(3),
    outline-variant: ink(1.5),

    inverse-surface:    color-at(p, inverse),
    inverse-on-surface: color-at(p, foreground(inverse, target(level, 7))),

    shadow: rgb("000"),
    scrim:  rgb("000"),
  )
  (roles, highest, high, inverse)
}

// 亮端必先计算；暗端只在分支需要时计算，error 分支复用同一次结果。
#let accent-tones(name, p, variant, dark) = {
  let neutral    = variant == "neutral"
  let spot       = variant == "tonal-spot"
  let vivid      = variant == "vibrant"
  let expressive = variant == "expressive"

  let hi        = edge(p)
  let dark-edge = edge.with(p, from-dark: true)

  let main      = hi
  let dim       = calc.min(hi, 90)
  let light-box = 90
  let dark-box  = 30

  if name == "primary" {
    if neutral {
      main = if dark { 80 } else { 40 }
      dim  = 85
    } else if spot {
      if dark {
        main     = 80;
        dark-box = calc.clamp(dark-edge(), 35, 93)
      }
      light-box = calc.min(hi, 90)
    } else {
      main = calc.min(
        hi,
        if expressive and is-yellow(p.hue) { 25 } else if cyan(p) { 88 } else { 98 }
      )
      dim = hi
      if expressive {
        light-box = calc.clamp(hi, 78, if cyan(p) { 88 } else { 90 })
        dark-box  = calc.clamp(hi, 30, 93)
      } else {
        light-box = calc.clamp(hi, 66, if cyan(p) { 88 } else { 93 })
        if dark {
          dark-box = calc.clamp(dark-edge(), 66, 93)
        }
      }
    }
  } else if name == "secondary" {
    dark-box = 25
    if neutral {
      if dark { main = calc.min(dark-edge(), 98) }
      dim = 85
    } else if vivid {
      main      = calc.min(hi, if dark { 90 } else { 98 })
      light-box = calc.clamp(hi, 84, 90)
      if dark {
        dark-box = calc.clamp(dark-edge(), 30, 40)
      }
    } else {
      if dark { main = 80 }
      if expressive {
        light-box = calc.clamp(hi, 90, 95);
        dark-box  = 15
      }
    }
  } else if name == "tertiary" {
    let cool = (expressive or vivid) and cyan(p)
    main = calc.min(hi, if cool { 88 } else if dark { 98 } else { 100 })
    if not spot { dim = hi }

    light-box = if expressive {
      calc.clamp(hi, 75, if cool { 88 } else { 100 })
    } else if neutral {
      calc.min(hi, 96)
    } else if vivid {
      calc.max(hi, 72)
    } else {
      hi
    }
    dark-box = if expressive {
      calc.clamp(hi, 75, if cool { 88 } else { 93 })
    } else {
      calc.min(hi, 93)
    }
  } else {
    let lo = dark-edge()
    light-box = calc.min(hi, 90)
    dim       = lo
    if dark {
      main     = calc.min(lo, 98);
      dark-box = calc.clamp(lo, 30, 93)
    }
  }

  (main, dim, if dark { dark-box } else { light-box }, light-box, hi)
}

// 2025 版背景色避开难以搭配文字的中间带。fixed-dim 是例外，须严格比 fixed 暗 5 阶。
#let snap(t) = if t >= 57 { calc.max(65, t) } else { calc.min(49, t) }

#let roles(palettes, variant, dark, level) = {
  let (roles, highest, high, inverse) = surfaces(palettes.neutral, variant, dark, level)
  let container(t) = if level > 0 { snap(adjust(level, t, highest, target(level, 1.5))) } else { t }

  for name in ("primary", "secondary", "tertiary", "error") {
    let p = palettes.at(name)
    let paint(t)       = color-at(p, t)
    let ink(bg, ratio) = paint(foreground(bg, target(level, ratio)))

    let (main, dim, box, fixed, hi) = accent-tones(name, p, variant, dark)
    box  = container(box)
    main = if dark { calc.max(main, box + 5) } else { calc.min(main, box - 5) }
    main = snap(adjust(level, main, highest, target(level, 4.5)))
    dim  = snap(adjust(level, calc.min(dim, main - 5), high, target(level, 4.5)))

    roles.insert(name,                        paint(main))
    roles.insert(name + "-dim",               paint(dim))
    roles.insert("on-" + name,                ink(main, 6))
    roles.insert(name + "-container",         paint(box))
    roles.insert("on-" + name + "-container", ink(box, if name == "error" { 4.5 } else { 6 }))

    if name == "primary" {
      roles.insert("surface-tint",    roles.primary)
      roles.insert("inverse-primary", paint(adjust(level, hi, inverse, target(level, 6))))
    }

    if name != "error" {
      fixed = container(fixed)
      let fixed-dim = calc.max(0, fixed - 5)

      roles.insert(name + "-fixed",                 paint(fixed))
      roles.insert(name + "-fixed-dim",             paint(fixed-dim))
      roles.insert("on-" + name + "-fixed",         ink(fixed-dim, 7))
      roles.insert("on-" + name + "-fixed-variant", ink(fixed-dim, 4.5))
    }
  }
  roles
}
