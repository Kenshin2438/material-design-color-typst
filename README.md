# material-design-color-typst

用一个种子色在 Typst 中生成 Material 3 的浅色和深色配色方案，以及对应的色板。

> **AI 参与说明**：本项目使用 AI 辅助开发、审查代码和编写文档。

## 用法

在仓库根目录新建 `main.typ`：

```typst
#import "lib.typ": material-colors

#let theme = material-colors("#0066b1")
#let c = theme.light // 换成 theme.dark 即可使用深色方案

#block(fill: c.primary-container, inset: 8pt)[
  #text(fill: c.on-primary-container)[Hello, Typst!]
]
```

种子色可以是十六进制字符串或 Typst 颜色。`theme.source` 是转换后的 sRGB 颜色，必须不透明。生成的主色 `c.primary` 不一定与它相同。

- 默认参数为 `spec: "2021"`、`variant: "tonal-spot"`、`contrast: 0`（范围 −1 到 1）。
- `spec: "2025"` 适用于 `tonal-spot`、`expressive`、`vibrant` 和 `neutral`，其他变体仍使用 2021 规范。
- 用 `(theme.palettes.primary)(40)` 取色，色调范围为 0–100。深色方案使用 `theme.dark-palettes`。

在仓库根目录生成[示例色卡](examples/color-chart.typ)：

```sh
typst compile --root . examples/color-chart.typ color-chart.pdf
```

原创部分采用 [MIT](LICENSE) 许可，改编自 Material Color Utilities 的部分采用 [Apache-2.0](LICENSE-APACHE) 许可，详见 [NOTICE](NOTICE)。
