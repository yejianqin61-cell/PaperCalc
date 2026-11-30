# T-P2-01 固定并打包 libbf

## 1. Where this task sits

- Phase 2 计算内核在 iOS 上跑通：为 App 和 macOS 单测提供可链接的 libbf。
- 移动 R-4 基础运算打底、R-12 许可证合规中的 libbf 来源记录。
- 开始前无需前置；完成后供 T-P2-02 libbf 数值门面使用。

## 2. What the developer needs to know

**Read first**

- `docs/tasks/phase2-batch1.md` — 固定上游版本和本批边界。
- `scripts/build-symengine-xcframework.sh` — 现有跨平台静态库构建习惯。
- `Package.swift` — SwiftPM binary target 的接入位置。

**Settled**

- 使用官方包 `https://bellard.org/libbf/libbf-2025-06-03.tar.gz`（Phase 2 批次决策）。
- 对 curl 下载得到的 gzip 原文件计算 SHA-256，必须等于 `4B23394D67A4A3C3266A38B66831094523FFFB5D01974A5C05A0327B36B0A340`；不要对解压后的 tar 数据计算。
- libbf 为 MIT；保留上游版权与许可证文本（官方页面及压缩包）。

**Edges and seam**

- 只增加 libbf 的获取、校验、编译和 XCFramework 接入；不改 SymEngine 桥接。
- Seam：macOS CI 的 framework 构建步骤；不新增测试目标。

**Run**

- `bash scripts/build-libbf-xcframework.sh`
- `swift build`（在 macOS 已生成 framework 后）。

**Unknowns**

- 上游可能更改源码文件清单；校验通过但 C 编译失败时，保存完整首个编译错误并停止，不猜文件替代。

## 3. The workflow

1. 阅读第二部分并用一句话复述任务。
2. 编写脚本，让下载、哈希校验与构建步骤可重复执行。
3. 先运行脚本并确认 hash 失败时不会继续编译。
4. 构建 macOS、iOS Simulator 和 iOS arm64 静态库，再生成 XCFramework。
5. 在 macOS CI 调用脚本并运行 SwiftPM 构建。
6. 提交本任务的独立 commit。

## 4. The test cases

| Case | Input | Expected | Seam |
|---|---|---|---|
| 1 | 固定下载包 | hash 与批次文档一致 | 构建脚本 |
| 2 | macOS、Simulator 与 arm64 | XCFramework 三个平台 slice 均存在 | 构建脚本 |
| 3 | 非 macOS 的 `swift build` | 不要求生成 iOS framework | SwiftPM |
