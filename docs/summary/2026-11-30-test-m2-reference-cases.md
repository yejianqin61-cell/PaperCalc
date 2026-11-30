# 2026-11-30 M2 方程与函数图像参考用例（m2-a3-reference-cases）

窗口：2026-11-30 本轮；基线 `origin/main` `2c53441`（PR #4/#5 合并后；A3 初版基于 `0242fb7`）。

## 1. Headline

**本轮：5 项变更，5 项完成。9 条 M2 参考用例全部通过，9 个故意写错的 mutation 全部被拒绝；300 题 CAS 与 81 条输入用例已接入 Linux CI 并在本地复跑通过。**

| # | 变更 | 位置 | 类型 | 状态 | 对读者的意义 |
|---|---|---|---|---|---|
| C-1 | 9 条独立方程/图像参考用例 | `tests-spec/cas/m2_cases.json` | New | Done | A1/A2 可按 `M2-EQ-00x` / `M2-GR-00x` 对照精确解、数值解、无实根、断点与交点 |
| C-2 | 现有校验入口扩展到 M2 | `tests-spec/cas/verify_cas.py` | Changed | Done | 一个命令同时校验旧 300 题与新 9 条，不另建测试框架 |
| C-3 | 9 条错误 mutation 的拒绝记录 | `tests-spec/cas/m2_verification_report.json` | New | Done | 证明校验器在期望值写错时会失败，而不是只会全绿 |
| C-4 | 字段、运行方式与边界说明 | `tests-spec/cas/README.md`、`tests-spec/README.md` | Changed | Done | 后续同学不用读脚本就能加用例或复现结果 |
| C-5 | Linux CI 执行 Python 参考用例 | `.github/workflows/ci.yml` | Changed | Done | PR 不再只跑 Swift；300 题、9 条 M2 和 81 条输入用例每次推送都实际执行 |

Routine：`verification_report.json` 重跑后内容未变，仅工作区的行尾标记被 Git 刷新。

## 2. What it means

这轮把 M2 的验收从计划里的五行表格，变成 9 条可执行、可证伪的参考用例。方程侧明确区分精确实根、二重根、无实根和只能数值求解；图像侧把根、极值、断点与交点写成可复核坐标，其中 `1/x` 的极点和可去间断点分别标注，避免绘图时把断点连起来。

校验器不是只跑绿：9 个错误副本（错根、丢重数、把数值解标成精确解、错极值、漏断点、错交点、把极点当可去间断点等）全部被拒绝。Linux CI 现在固定 Python 3.11、`sympy==1.14.0`、`mpmath==1.3.0`，在 Swift 构建前执行 `verify_cas.py` 和输入顺序校验，所以这两组参考用例不再只靠本地手动跑。复现命令：`python -I tests-spec/cas/verify_cas.py`，期望两行 `OK: 300/300 ...` 与 `OK: 9/9 M2 ... mutations 9/9 rejected`；旧用例用 `python -I tests-spec/input-order/validate_input_order_cases.py`，输出 `OK: 81 cases ...`。

## 3. Still open

- 二/三元一次方程组尚未覆盖；计划 R-1 包含它，但 A3 任务书只要求一元方程与直角坐标曲线。
- 图像只有 5 条代表用例，极坐标、参数图、三维图和多函数叠加的交互不在本批。
- 数值方程只覆盖单实根；多实根、近重根和数值不收敛的分类尚未覆盖。
- 断点只覆盖极点与可去间断点；跳跃间断与振荡间断尚未覆盖。
- CI 的 Python 步骤只在 Linux job 跑；macOS job 仍只跑 Swift，这是有意避免重复。
- PR 尚未合并；A1/A2 的实现应按上述 ID 引用本批用例，不要改期望值来迎合实现。
