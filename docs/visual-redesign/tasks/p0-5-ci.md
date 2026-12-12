# P0-5 CI 调用同一个门禁

## 1. 这个任务在哪

- **阶段 0 本机能证明界面代码可编译**。
- 推动 R-14 一条命令的本机门禁：本机和 CI 用同一套检查。
- 开始前：P0-4 门禁入口脚本。等它的：无。

## 2. 开发者需要知道的

**先读**

- `.github/workflows/ci.yml` — 现有三个任务
- `scripts/gate/gate.py` — 阶段名和参数

**已经定了**

- 新增一个 `gate` 任务，跑在 Ubuntu 上，不改现有三个任务的步骤（计划阶段 0）。
- `swift` 阶段现有 `linux` 任务已经覆盖，CI 的 `gate` 任务只跑 `rules` 和 `typecheck`。

**边界和测试入口**

- 只改 `.github/workflows/ci.yml`。

**运行**

- `python -c "import yaml,sys;yaml.safe_load(open('.github/workflows/ci.yml',encoding='utf-8'))"`

**可能卡住**

- 本机没有 PyYAML：改用容器里的解析器验证，仍不行就停下上报。

## 3. 步骤

1. 读上面两处，用一句话复述任务。
2. 加 `gate` 任务：检出时带完整历史，安装 Python，运行两个阶段。
3. 解析一遍 YAML。
4. 提交。

## 4. 测试用例

| 用例 | 输入 | 期望 | 入口 |
|---|---|---|---|
| 1 | 修改后的工作流 | YAML 解析成功 | 解析命令 |
| 2 | 工作流里的门禁命令 | 与本机命令一致 | 人工对照 |
