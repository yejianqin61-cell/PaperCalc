# 阶段 6 总结：门面、动态字体适配与 Mac 一键脚本

2026-12-12 · 范围：提交 `f5cd7ee..66b17eb` · 对比基线：[执行计划](../plan.md)的「阶段 6 门面与适配」

表里的「已完成」指代码写完、全量门禁通过，不含 Xcode 真编译与真机安装。

## 1. 结论

**阶段 6 的代码写完、全量门禁通过：三版正式图标与启动底色入库、包名与类名去掉 Prototype/Demo、非公式与非键盘字号全部改为动态字体样式并统一语义色、Mac 一键运行脚本与 README 已就绪。**

| 编号 | 改动 | 位置 | 类型 | 状态 | 对读者意味着什么 |
|---|---|---|---|---|---|
| C-1 | 纯标准库脚本生成浅色、深色、着色三版 1024px 图标、macOS 各尺寸及启动底色 `LaunchBackground` | `scripts/brand/make_icons.py`、`ios/PaperCalcApp/Assets.xcassets` | 新增 | 已完成 | 主屏和启动页有正式图标与底色，门禁自动核查尺寸与无透明通道 |
| C-2 | 应用入口、探针视图、测试与包名统一为 `PaperCalc` / `com.papercalc.app` | `ios/`、`Sources/PaperCalcUI/`、`Tests/` | 改动 | 已完成 | 代码与工程配置不再残留 `Prototype` 或 `Demo`，门禁规则自动拦截 |
| C-3 | 非公式与非键盘页面的写死字号改为系统动态文字样式；键盘加 `xxxLarge` 字号上限，开启「减少动态效果」时不缩放 | `Sources/PaperCalcUI/`、`ios/PaperCalcApp/EngineProbeView.swift` | 改动 | 已完成 | 字号随系统设置缩放，键盘不被超大字号撑坏，门禁禁止新增非白名单 `.system(size:` |
| C-4 | 错误与警告文字统一走 `Colors.xcassets` 语义色（新增 `warning`，调优浅色 `error`），门禁校验深浅色存在性与 ≥4.5:1 对比度 | `Sources/PaperCalcUI/Resources/Colors.xcassets`、`scripts/gate/rules.py` | 改动 | 已完成 | 深色与浅色模式下错误和提示均满足 WCAG AA 对比度 |
| C-5 | 新增 Mac 一键启动与工具自检脚本 `scripts/run-ios.sh` 及项目 `README.md` | `scripts/run-ios.sh`、`scripts/tests/test_run_ios.py`、`README.md` | 新增 | 已完成 | Mac 到手后一条命令完成依赖检查、数学库构建、工程生成、模拟器启动与安装运行 |

## 2. 这意味着什么

视觉改版执行计划中的阶段 0、2、3、4、5、6 界面与门面改造全部落地。固定字号、旧命名残留、图标规格、语义色缺失与对比度不足均已固化进 `scripts/gate/rules.py` 自动拦截。

## 3. 还没做的

- `Assets.xcassets`、`Info/PaperCalcApp.plist`、`ios/project.yml` 与 `scripts/run-ios.sh` 尚未在真实 macOS + Xcode 环境执行实跑。
- 最大动态字体下各页面的实际换行、重叠与 VoiceOver 焦点顺序，仍需在模拟器或真机上人工走查（本期未在苹果设备上验证）。
- 真机签名与安装需在 Mac 到手后配置 Apple ID / 开发者团队签名。
