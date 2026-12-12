# PaperCalc

原生 iOS / iPadOS / macOS 结构化科学计算器——按纸面书写顺序输入，算前实时检验，精确值与小数一键切换。

## 1. 在 Mac 上一键启动（iOS 模拟器）

前置工具（脚本只做检查，不会自动安装）：

- **Xcode 16+**（含 iOS 18 Simulator Runtime）：从 Mac App Store 安装后执行 `sudo xcode-select -s /Applications/Xcode.app`
- **XcodeGen**：`brew install xcodegen`
- **CMake**：`brew install cmake`

在克隆后的仓库根目录执行：

```bash
bash scripts/run-ios.sh --check
bash scripts/run-ios.sh
```

`scripts/run-ios.sh` 会依次完成：

1. 检查 `xcodebuild`、`xcrun`、`xcodegen`、`cmake` 是否就绪；
2. 若缺少 `.build/LibBF.xcframework` 或 `.build/SymEngine.xcframework` 则在本地编译（首次编译 SymEngine 约需数分钟，后续复用）；
3. 通过 `xcodegen` 从 `ios/project.yml` 生成 `ios/PaperCalcApp.xcodeproj`；
4. 自动挑选并启动可用的 iPhone 模拟器（优先 iOS 18 的 iPhone 16）；
5. 编译 `PaperCalcApp`、安装至模拟器并直接打开 `com.papercalc.app`。

在 Mac 本机运行 UI 测试：

```bash
SIM_UDID="$(python3 scripts/select_ios_simulator.py | cut -d'|' -f1)"
xcodebuild test \
  -project ios/PaperCalcApp.xcodeproj \
  -scheme PaperCalcApp \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  CODE_SIGNING_ALLOWED=NO
```

## 2. 在 Linux / Windows 上运行本地验证门禁

本地门禁（`scripts/gate/gate.py`）串联三道检查：源码规则（`rules`）、iOS/macOS 双平台界面桩编译检查（`typecheck`）、以及 Swift 包全量单元测试（`swift`）。在装有 Docker（`swift:6.0`）的机器或装有原生 Linux Swift 6.0 工具链的机器上均可直接运行：

```bash
python3 -m unittest discover -s scripts/gate/tests
python3 scripts/gate/gate.py
```

只跑单个阶段或过滤部分测试：

```bash
python3 scripts/gate/gate.py --only rules --only typecheck
python3 scripts/gate/gate.py --only swift --filter PaperCalcUITests
```

## 3. 云端 Mac 截图基线与演示录屏（GitHub Actions）

在没有 Mac 的开发机（Linux 或 Windows）上，已登录 `gh`（`gh auth login`）且仓库启用 GitHub Actions 后，可用一条脚本触发云端 Mac 编译、采集多设备深浅色截图基线及 H.264 演示录屏并下载到本地：

```bash
python3 scripts/fetch-cloud-demo.py --output-dir .build/cloud-demo
```

也可以直接用 `gh` 分步执行：

```bash
gh workflow run visual-demo.yml --ref feat/visual-redesign
gh run watch
gh run download --name visual-redesign-evidence --dir .build/cloud-demo
```

## 4. 目录结构

- `Sources/MathEditorCore`：结构化公式树、光标编辑、算前检验、精确与符号/数值模型、本机历史与同步核心（跨平台纯 Swift）
- `Sources/MathSolverCore` / `Sources/LibBFBridge` / `Sources/SymEngineBridge`：高精度浮点（libbf）与符号多项式（SymEngine）原生桥接
- `Sources/PaperCalcUI`：SwiftUI 界面组件、数学排版转换、分页键盘、分组工具页、函数图像、历史与设置
- `ios/`：XcodeGen 工程规格（`project.yml`）、iOS/macOS 应用入口、应用图标与启动色资源、UI 测试
- `scripts/`：构建脚本、图标生成脚本、本地门禁与模拟器选择工具
- `tests-spec/`：输入回放规范、CAS 独立参考题库与数值精度对照脚本
