// 在本包根目录运行：typst compile --root . examples/color-chart.typ color-chart.pdf
#import "../lib.typ": material-colors

// 这里可以改种子色、规范、变体和对比度。底部色阶取浅色方案，深色可用 theme.dark-palettes。
#let theme = material-colors(
  "#0066b1",
  spec:     "2025",
  variant:  "expressive",
  contrast: 0
)
#let light = theme.light

#let mono   = text.with(font: "DejaVu Sans Mono", size: 8pt)
#let hex(c) = mono(upper(c.to-hex()))

#set page(paper: "a4", margin: 16mm, fill: light.surface)
#set text(size: 11pt, fill: light.on-surface)
#set par(leading: 5pt)

#grid(
  columns:       (1fr, auto, auto),
  column-gutter: 4mm,
  align:         horizon,
  text(size: 35pt)[Color roles],
  [Seed color \ #hex(theme.source)],
  circle(radius: 7mm, fill: theme.source),
)
#v(3mm)
#mono[Material #theme.spec / #theme.variant / Contrast #theme.contrast]

// 同一张色卡分别传入 theme.light 和 theme.dark；文字使用对应的 on-* 角色。
#let swatch(name, fill, ink) = block(
  width:  100%,
  fill:   fill,
  inset:  4mm,
  radius: 2mm
)[
  #set text(fill: ink)
  #name
  #v(1mm)
  #hex(fill)
]

#let scheme(title, colors) = block(
  width:  100%,
  fill:   colors.surface,
  radius: 4mm,
  stroke: 0.5pt + colors.outline,
  inset:  5mm,
)[
  #set text(fill: colors.on-surface)
  #text(21pt, title) #h(1fr) Surface #hex(colors.surface)
  #v(3mm)
  #grid(
    columns: (1fr, 1fr),
    gutter:  1.5mm,
    ..("primary", "secondary", "tertiary", "error").map(role => (
      swatch(
        upper(role.first()) + role.slice(1),
        colors.at(role),
        colors.at("on-" + role)
      ),
      swatch(
        [Container],
        colors.at(role + "-container"),
        colors.at("on-" + role + "-container")
      ),
    )).flatten(),
  )
  #v(3mm)
  Surface containers #h(1fr) #mono[Lowest to highest]
  #v(1mm)
  #grid(
    columns: (1fr,) * 5,
    ..(
      colors.surface-container-lowest,
      colors.surface-container-low,
      colors.surface-container,
      colors.surface-container-high,
      colors.surface-container-highest,
    ).map(c => rect(
      width:  100%,
      height: 7mm,
      fill:   c,
      stroke: none
    ))
  )
]

#v(4mm)
#grid(
  columns: (1fr, 1fr),
  gutter:  4mm,
  scheme([Light], theme.light),
  scheme([Dark],  theme.dark),
)

#v(7mm)
#text(23pt)[Light palettes] #h(1fr) #mono[(theme.palettes.primary)(40) =] #hex((theme.palettes.primary)(40))
#v(3mm)
// 每个色板都是函数，可取 0 到 100 之间的色调。
#let tones = range(0, 101, step: 10)
#grid(
  columns:    (30mm,) + (1fr,) * tones.len(),
  row-gutter: 1mm,
  align:      horizon,
  [Tone],
  ..tones.map(t => align(center, mono(str(t)))),
  ..("primary", "secondary", "tertiary", "neutral", "neutral-variant", "error").map(role => (
    mono(role),
    ..tones.map(t => rect(
      width:  100%,
      height: 10mm,
      fill:   theme.palettes.at(role)(t),
      stroke: none
    )),
  )).flatten(),
)
