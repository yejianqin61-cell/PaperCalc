# PaperCalc 第三方许可证

2026-12-06 · v0.1

| 组件 | 版本来源 | 许可证 |
|---|---|---|
| libbf | `scripts/build-libbf-xcframework.sh` 中的 2025-06-03 源码包 | [MIT](libbf-MIT.txt) |
| SwiftMath | `Package.resolved` 中的固定提交 | [MIT](https://github.com/yejianqin61-cell/SwiftMath/blob/8772da827f8a96a0224ec6e839a50602c70a4f6f/LICENSE) |
| SymEngine | `scripts/build-symengine-xcframework.sh` 中的固定提交 | [MIT](https://github.com/symengine/symengine/blob/2f6f98537d0575b08f46a40b8065d145a23bc890/LICENSE) |
| Boost.Multiprecision | SymEngine 源树内置的 Boost 头文件 | [Boost Software License 1.0](https://www.boost.org/LICENSE_1_0.txt) |
| 数学字体 | SwiftMath 的字体资源包 | [字体与随包许可证](https://github.com/yejianqin61-cell/SwiftMath/tree/8772da827f8a96a0224ec6e839a50602c70a4f6f/Sources/SwiftMath/mathFonts.bundle) |

## 锁定 SwiftMath 字体资源核对

以下为锁定提交 `8772da827f8a96a0224ec6e839a50602c70a4f6f` 的 `mathFonts.bundle` 中 OTF 字体；依据字体内版权及许可证元数据列出，并非法律结论。

| 字体文件 | 字体元数据所载许可证 |
|---|---|
| Asana-Math.otf | SIL Open Font License 1.1 |
| Euler-Math.otf | SIL Open Font License 1.1 |
| FiraMath-Regular.otf | SIL Open Font License 1.1 |
| Garamond-Math.otf | SIL Open Font License 1.1 |
| KpMath-Light.otf、KpMath-Sans.otf | SIL Open Font License 1.1 |
| LeteSansMath.otf | SIL Open Font License 1.1 |
| LibertinusMath-Regular.otf | SIL Open Font License 1.1 |
| NotoSansMath-Regular.otf | SIL Open Font License 1.1 |
| latinmodern-math.otf、texgyretermes-math.otf | GUST Font License，见字体版权字段 |
| xits-math.otf | 字体元数据指向 STIX 字体许可；随包 `OFL.txt` 标题为 STIX Font License |

随包文本原样保存在 [GUST Font License](swiftmath-GUST-FONT-LICENSE.txt)、[STIX Font License](swiftmath-STIX-FONT-LICENSE.txt) 和 [字体包 MIT 文本](swiftmath-font-bundle-MIT.txt)。字体包的 `LICENSE` 是 MathChat MIT 文本，不应视为全部字体的许可证。SIL OFL 字体的具体版权、保留字体名和许可文本应以各字体元数据及上游资料为准。

SwiftMath 的 Package.swift 复制整个字体资源包；实际发布候选包仍需检查字体及许可证是否随包、逐项版权声明和 GUST 引用的 LPPL 条款是否完整，并核验其他依赖的传递许可证。
