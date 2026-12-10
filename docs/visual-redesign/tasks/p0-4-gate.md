# P0-4 一条命令的门禁入口

## 1. 这个任务在哪

- **阶段 0 本机能证明界面代码可编译**。
- 推动 R-14 一条命令的本机门禁：串起规则、类型检查、Linux 测试。
- 开始前：P0-1 桩模块、P0-3 三条规则。等它的：P0-5 接进 CI。

## 2. 开发者需要知道的

**先读**

- `scripts/test-linux.ps1` — 现在怎么用容器跑 Swift
- `.github/workflows/ci.yml` — Linux 任务的 Swift 命令
- `docs/visual-redesign/plan.md` — 门禁分几层

**已经定了**

- 入口是 `scripts/gate/gate.py`，只用标准库，Windows、Linux、macOS 都能跑。
- Swift 一律在 `swift:6.0` 容器里跑，缓存放具名卷，源码只读挂载。

**边界和测试入口**

- 阶段名固定为 `rules`、`typecheck`、`swift`。`--only 名字` 只跑一个。
- 任一阶段失败，退出码非 0，末尾列出每个阶段的通过或失败。

**运行**

- `python scripts/gate/gate.py`

**可能卡住**

- Git Bash 改写容器路径：用 Python 直接调 `docker`，不经过 shell。

## 3. 步骤

1. 读上面三处，用一句话复述任务。
2. 写参数解析和阶段调度。
3. `rules` 阶段调用 P0-3 三条规则。
4. `swift` 阶段在容器里跑 `swift build` 和 `swift test`。
5. 打印汇总，设置退出码。
6. 跑一遍完整门禁。
7. 提交。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | 干净分支 | 三个阶段全过，退出码 0 | `gate.py` |
| 2 | 给源码加一行注释 | `rules` 失败，指出文件行号 | `gate.py --only rules` |
| 3 | `--only nope` | 退出码非 0，列出可选阶段 | `gate.py` |
