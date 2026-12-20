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

`theme.source` 是种子色转换后的 sRGB 颜色，生成的主色 `c.primary` 不一定与它相同。文字和图标可用与底色配套的 `on-*` 颜色，如上例中的 `on-primary-container`。

## 参数选择

| 参数 | 默认值 | 如何选择 |
| --- | --- | --- |
| `seed` | 必填，首个位置参数 | 传入不透明的十六进制色值（如 `"#0066b1"`）或 Typst 颜色（如 `rgb("0066b1")`）。 |
| `variant` | `"tonal-spot"` | 控制配色风格，见下表。 |
| `spec` | `"2021"` | 选 `"2021"` 可使用全部变体；选 `"2025"` 可使用新版配色规则和 `primary-dim` 等角色。也可传整数 `2021` 或 `2025`。 |
| `contrast` | `0` | `-1` 为低对比度，`0` 为标准，`0.5` 为中等，`1` 为高。可取 `-1` 到 `1` 之间的任意数值。 |

| 想要的效果 | `variant` | 支持的规范 |
| --- | --- | --- |
| 主色沿用种子色的色相，整体柔和 | `"tonal-spot"` | 2021、2025 |
| 用差异较大的色相区分强调色 | `"expressive"` | 2021、2025 |
| 主色鲜艳醒目 | `"vibrant"` | 2021、2025 |
| 降低彩度，保留少量色彩 | `"neutral"` | 2021、2025 |
| 主色和背景都用灰阶 | `"monochrome"` | 2021 |
| 主色板保留种子色的色相和彩度，第三色取补色 | `"fidelity"` | 2021 |
| 主色板同 `"fidelity"`，第三色取邻近色 | `"content"` | 2021 |
| 在灰阶背景上突出彩色强调色 | `"rainbow"` | 2021 |
| 主色和次色的色相偏移 −50°，第三色沿用种子色的色相 | `"fruit-salad"` | 2021 |

`variant` 和 `spec` 分别设置。例如，要使用 2025 版的 `"expressive"` 并提高对比度：

```typst
#let theme = material-colors("#0066b1", variant: "expressive", spec: "2025", contrast: 0.5)
```

如果所选变体只支持 2021，即使指定 `spec: "2025"` 也会自动使用 2021。可通过 `theme.spec` 查看实际使用的规范。

## 色板与示例色卡

用 `(theme.palettes.primary)(40)` 从浅色方案的主色板取色，色调范围为 0（黑）到 100（白）。深色方案请用 `theme.dark-palettes`，因为 2025 版的浅色和深色方案可能使用不同的色板。

在仓库根目录生成[示例色卡](examples/color-chart.typ)：

```sh
typst compile --root . examples/color-chart.typ color-chart.pdf
```

## 测试

```sh
typst compile --root . tests/main.typ tests/main.pdf
```

## 许可

原创部分采用 [MIT](LICENSE) 许可，改编自 Material Color Utilities 的部分采用 [Apache-2.0](LICENSE-APACHE) 许可，详见 [NOTICE](NOTICE)。
