# P1A-4 跨平台云端触发与下载脚本

## 1. 这个任务在哪

- **阶段 1A 截图与演示工作流**。
- **本任务落地 R-13 一条命令触发工作流、等待完成并下载截图和演示视频**。
- **前置**：P1A-3。**等它的**：阶段 1A 总结。

## 2. 开发者需要知道的

**先读**

- `.github/workflows/visual-demo.yml` — 工作流文件名与上传产物名 `visual-redesign-evidence`。
- `README.md` §3 — 用法说明。

**已定**

- Python 脚本 `scripts/fetch-cloud-demo.py`（在 Windows、Linux、macOS 上均可用一条命令执行），封装 `gh workflow run`、`gh run list`、`gh run watch`、`gh run download`。
- `--check` 检查 `gh` 是否存在并打印执行步骤，不发起网络请求。
- 若演示工作流部分步骤失败但已产出录像，仍继续执行 `gh run download` 取回已上传产物，最后返回非零提醒检查失败步骤。

**运行**

- `python -m unittest discover -s scripts/tests -p 'test_fetch_cloud_demo.py'`
