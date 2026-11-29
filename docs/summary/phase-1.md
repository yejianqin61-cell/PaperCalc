# PaperCalc Phase 1 摘要

2026-11-29 · v0.1 · 基线：04-开发计划 Phase 1

## 1. 结论

**公式树、IR 草案和首批编辑操作已写入；Windows Swift 环境仍无法构建，行为暂未验证。**本轮完成 3 份任务简报和 3 个实现/测试提交。Swift 6.4.3 和官方 VS 2022 依赖已安装；`swift build` 仍报无法加载标准库。

| # | 变化 | 位置 | 类型 | 状态 | 对读者的意义 |
|---|---|---|---|---|---|
| C-1 | 定义公式节点、光标与 IR 草案 | `Sources/`、`docs/ir-draft.md` | 新增 | 完成 | 前端可评审首版结构契约 |
| C-2 | 实现数字、变量、分数和函数输入 | `Sources/` | 新增 | 进行中 | 代码已写，尚无通过构建的证据 |
| C-3 | 增加 3 组输入行为测试 | `Tests/` | 新增 | 进行中 | 关键序列有断言，尚未运行成功 |
| C-4 | 拆出 3 份实现任务简报 | `docs/tasks/` | 新增 | 完成 | 后续可按任务边界继续开发 |

常规：初始化本地 `main` 仓库；提交使用 Ye Jianqin / yejianqin61@gmail.com。

## 2. 影响

首版数据模型明确了公式格子与光标的表达方式，编辑代码也覆盖了分数吸入和幽灵括号路径。Windows 上缺 Swift 标准库，编译器无法验证实现，因此本轮不能确认目标序列已经跑通。

## 3. 尚未完成

- `swift build` 报错：`unable to load standard library for target 'x86_64-unknown-windows-msvc'`。因此 `swift test` 未能运行，行为尚未验证。
- `tests-spec/input-order/` 当前没有输入顺序规范文件，因此尚未与 Test bot 的用例对照。
- 本地改动 `design/` 和 `docs/swiftmath-feasibility.md` 是其他并行工作留下的未提交内容，本轮未触碰。

## 变更记录

- 2026-11-29 v0.1：记录 Phase 1 首轮实现与验证状态。


