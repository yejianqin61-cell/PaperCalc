# Task Brief: p2-3-cloud-run-audit

## 1. Where this task sits

- **Phase 2 — 洁净高光录屏与极速云端出片**，目标是在云端 Mac 生成 75–90 秒洁净无字幕高光录屏并抽帧验收通过。
- **本任务收口 R-5**：推送 `main`，实跑云端 `showcase-video.yml` 与 `ci.yml`，拉回成品视频与抽帧，逐帧视觉终审并写 `easy-summary`。
- **Starts after**：`p2-2-showcase-workflow`。**Waits on it**：目标完成。

## 2. What the developer needs to know

**Read first**

- `scripts/fetch-showcase-video.py` — 一键触发并下载高光录屏产物。
- `docs/visual-redesign/progress.md` — 需同步更新项目进度与最新交付产物路径。

**Settled**

- 若云端测试或视觉抽帧发现任何界面瑕疵或裁切问题，必须定位修复、补充回归检查并重录，直到画面洁净无误。

**Edges and seam**

- 运行远端 GitHub Actions 并检查本地 `.build/showcase-demo/` 产物；更新 `docs/ui-polish-and-showcase/summary.md` 与 `docs/visual-redesign/progress.md`。
- Seam：云端 `showcase-video.yml`、`ci.yml` 与实机关键帧人工/视觉审查。

**Run**

- `git push origin main`
- `python3 scripts/fetch-showcase-video.py --ref main --output-dir .build/showcase-demo`

**Unknowns**

- 云端 Mac 首次构建尚无缓存时需编译 SymEngine（约 25–35 分钟），后续重录命中缓存后约 10–15 分钟。

## 3. The workflow

1. 推送 `main` 到远端。
2. 触发 `showcase-video.yml` 并同步关注 `ci.yml` 运行状态。
3. 下载产物到 `.build/showcase-demo/`，核对 `papercalc-showcase-hd.mp4` 与 `papercalc-showcase-wechat.mp4`（≤15 MB）均存在且有效。
4. 逐张检查云端抽取的关键帧（主屏最近历史、函数图像标注、二维矩阵网格、紧凑历史列表、深色模式），确认无裁切、无重叠、无黑屏。
5. 按 `easy-summary` 产出 `docs/ui-polish-and-showcase/summary.md` 并更新 `docs/visual-redesign/progress.md` 后提交推送。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | `showcase-video.yml` 云端实跑 | 结论 `success` | `gh run watch` |
| 2 | `ci.yml` 云端实跑 | 结论 `success` | `gh run watch` |
| 3 | 本地 `.build/showcase-demo/` 产物 | 包含有效原画版 MP4 与 ≤15 MB 微信直发版 MP4 及关键帧 | 文件检查与视觉审查 |
