# P6-4 Mac 一键脚本和 README

## 1. 这个任务在哪

- **阶段 6 门面与适配**。
- **本任务落地 R-1 在 Mac 上一键跑起来**。
- **前置**：P6-2 定下包名。**等它的**：阶段总结。

## 2. 开发者需要知道的

**先读**

- `.github/workflows/ci.yml` 的 `macos` 任务 — 在 Mac 上从零到装进模拟器的全部命令。
- `scripts/select_ios_simulator.py` — 怎么挑模拟器，输出格式是 `udid|名字|系统`。
- `README.md`（如果没有就新建）。

**已定**

- 一条命令：`bash scripts/run-ios.sh`。顺序：查工具、缺二进制包才构建、生成工程、启动模拟器、编译、安装、打开。
- `--check` 只查工具并打印步骤，缺工具时逐个说明怎么装，返回非零。
- 不自动安装任何东西。

**边界与接缝**

- 只新增脚本和说明，不改现有构建脚本。

**运行**

- `docker run --rm -v "$PWD:/w" -w /w swift:6.0 bash scripts/run-ios.sh --check`（Linux 上应当报缺 Xcode 并返回非零）
- `python -m unittest discover -s scripts/tests -p 'test_run_ios.py'`

**会卡的地方**

- 没有 Mac，脚本实跑验证不了。总结里写明。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写脚本的只检查模式测试：用假的命令目录模拟缺工具和齐全两种情况。
3. 写脚本和 README。
4. 跑测试和门禁，提交。

## 4. 测试用例

| 输入 | 期望 |
|---|---|
| PATH 里没有 `xcodebuild`、`xcodegen`，跑 `--check` | 非零退出，两个名字都出现在提示里 |
| PATH 里放四个假命令，跑 `--check` | 零退出，打印步骤 |
| 不认识的参数 | 非零退出，打印用法 |
