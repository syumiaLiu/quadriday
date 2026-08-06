<p align="center">
  <img src="Resources/AppIcon-1024.png" width="128" alt="每日四象应用图标">
</p>

<h1 align="center">Quadriday · 每日四象</h1>

<p align="center"><strong>四个象限，清晰一天。</strong></p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="Apache License 2.0"></a>
</p>

每日四象是一款原生 macOS App，把日报中提取的 Todo 转换成清晰的四象限工作流。模型负责给出建议，人负责最终确认；规划、专注执行和 Inbox 分拣分别有独立布局。

> 当前状态：可运行的 macOS 14+ MVP。应用目前使用临时签名，尚未完成公证，建议先从源码构建并在本机使用。

![每日四象中文矩阵总览](docs/images/hero-matrix.zh-CN.png)

## 功能

- 按重要性与紧急性组织 Todo 的四象限面板。
- 三种纯图标布局：矩阵、聚焦、分拣。
- 面向日报自动化的版本化 JSON Inbox。
- 低置信度分类进入人工确认区。
- 使用 `⌘F` 跨全部状态全局搜索 Todo 关键词。
- 用户拖动后的象限不会被后续日报覆盖。
- 双击 Todo 展开详情；右键可审核、调整优先级、完成、归档、打开来源，或经二次确认后永久删除。
- 批次幂等、失败隔离和来源追溯。
- 本地原子 JSON 持久化，无账号、无云端依赖。
- 可在跟随系统、简体中文、English 之间即时切换。

## 环境要求

- macOS 14 Sonoma 或更新版本
- Swift 5.9 或更新版本
- Xcode Command Line Tools

## 快速开始

生成可双击的 App：

```sh
./Scripts/package-app.sh
```

应用会输出到 `.build/Quadriday.app` 并自动打开。导入仓库中的演示 Todo：

```sh
./Scripts/enqueue.sh ./Samples/sample.todo.json
```

不组装 `.app`、直接进行开发运行：

```sh
./Scripts/run.sh
```

需要隔离测试数据时，可指定独立目录：

```sh
QUADRIDAY_HOME=/absolute/path/to/test-data ./Scripts/run.sh
```

## 三种显示模式

| 模式 | 快捷键 | 适合场景 |
| --- | --- | --- |
| 矩阵 | `⌘1` | 总览并调整全部四个象限 |
| 聚焦 | `⌘2` | 把当天注意力放在 Q1 与 Q2 |
| 分拣 | `⌘3` | 审核不确定 Todo、处理日报导入 |

使用 `⌘⇧R` 重新扫描 Inbox。打开“每日四象 → 设置…”（`⌘,`）可切换界面语言；导入的 Todo 标题和日报原文不会被翻译。

## 日报 Todo 协议

通过队列脚本投递 JSON：

```sh
./Scripts/enqueue.sh /path/to/daily-report.todo.json
```

脚本先复制为临时文件，再原子重命名到 Inbox。最小 v1 数据如下：

```json
{
  "schemaVersion": 1,
  "sourceNamespace": "daily-report",
  "batchId": "daily-2026-08-03-run-01",
  "sourceReportId": "daily-summary-2026-08-03",
  "sourceUrl": "obsidian://open?vault=mdGit&file=personal_todo%2Fdayily_summary%2F2026-08%2F2026-08-03-daily-summary.md%23%E5%BE%85%E5%8A%9E%E8%BF%BD%E8%B8%AA",
  "generatedAt": "2026-08-03T18:30:00+08:00",
  "items": [
    {
      "externalId": "stable-todo-id",
      "title": "完成方案评审",
      "dueAt": "2026-08-04T15:00:00+08:00",
      "important": true,
      "urgent": true,
      "confidence": 0.93,
      "reason": "评审会阻塞本周里程碑",
      "sourceExcerpt": "日报中的原始句子"
    }
  ]
}
```

### 字段说明

| 范围 | 字段 | 必填 | 说明 |
| --- | --- | --- | --- |
| 批次 | `schemaVersion` | 是 | 当前必须为 `1` |
| 批次 | `sourceNamespace` | 是 | 生成系统的稳定标识 |
| 批次 | `batchId` | 是 | 本次生成批次的稳定标识 |
| 批次 | `sourceReportId` | 否 | 来源日报 ID |
| 批次 | `sourceUrl` | 否 | 整份来源报告的默认链接；填写时必须同时提供 `sourceReportId` |
| 批次 | `generatedAt` | 是 | ISO 8601 时间 |
| 任务 | `externalId` | 是 | 来源命名空间内稳定的 Todo ID |
| 任务 | `title` | 是 | 非空标题 |
| 任务 | `notes` | 否 | 来源侧补充信息 |
| 任务 | `dueAt` | 否 | ISO 8601 时间 |
| 任务 | `important`、`urgent` | 是 | 共同决定建议象限 |
| 任务 | `confidence` | 是 | `0` 到 `1`；低于 `0.75` 时进入待确认区 |
| 任务 | `reason`、`sourceExcerpt` | 否 | 人工确认时展示的依据 |
| 任务 | `sourceUrl` | 否 | 单个 Todo 的来源链接；优先于批次默认链接；省略时保留同报告旧值，设为 `null` 时清除覆盖 |

### Obsidian 深链

v1 协议的批次级和任务级 `sourceUrl` 都可以使用 Obsidian URI，`schemaVersion` 仍保持为 `1`。同一份报告的 Todo 建议只在批次级填写一次；某个 Todo 需要链接到单独标题或块时，再使用任务级字段覆盖。请使用 [Obsidian URI 官方格式](https://help.obsidian.md/Extending%2BObsidian/Obsidian%2BURI)：

```text
obsidian://open?vault=<vault>&file=<vault-relative-note%23heading>
```

`file` 查询参数是相对于 Vault 的笔记路径，末尾可以带 `#heading` 或 `#^block`。必须对完整的 `file` 值进行百分号编码，包括路径分隔符、片段标记、块标记和 Unicode 字符（例如 `/` 编码为 `%2F`、`#` 编码为 `%23`、`^` 编码为 `%5E`）。当 Vault 为 `mdGit`、来源值为 `personal_todo/dayily_summary/2026-08/2026-08-03-daily-summary.md#待办追踪` 时，应写为：

```text
obsidian://open?vault=mdGit&file=personal_todo%2Fdayily_summary%2F2026-08%2F2026-08-03-daily-summary.md%23%E5%BE%85%E5%8A%9E%E8%BF%BD%E8%B8%AA
```

需要先安装并至少启动一次 Obsidian，让 macOS 注册 `obsidian` URL Scheme。完整 v1 数据见 [Samples/obsidian.todo.json](Samples/obsidian.todo.json)。

身份和更新规则：

- `sourceNamespace + externalId` 是跨批次的 Todo 唯一键。
- `sourceNamespace + batchId` 是批次唯一键。
- 同一批次、相同字节重复投递会被安全忽略。
- 同一批次 ID 如果内容不同，文件会移入 `Failed`。
- 同一来源报告的后续导入漏写任务级链接时，会保留已有链接；切换到新报告时使用新报告的批次链接。
- 两个批次在同一 `generatedAt` 为同一报告提供不同链接时会拒绝导入，避免由文件顺序决定结果。
- App 不会把某个 Todo 的专属链接猜成整份报告的链接；旧数据应通过新的批次级 `sourceUrl` 显式回填。
- 新日报可以更新来源事实，但不能覆盖用户象限、确认结果、完成状态或归档状态。

通用完整示例见 [Samples/sample.todo.json](Samples/sample.todo.json)。

## 数据与隐私

默认数据目录：

```text
~/Library/Application Support/Quadriday/
  store-v1.json
  Inbox/
  Processed/
  Failed/
```

当前版本没有账号系统、遥测或后台网络服务。Todo、日报原文和已处理的来源文件均以本地明文保存；SHA-256 只用于导入幂等校验，不是加密。点击 `sourceUrl` 时，链接会交给系统注册的对应应用，例如 HTTP(S) 链接使用默认浏览器，`obsidian://` 链接使用 Obsidian。

从旧版 FourQuadrantPrototype 升级时，每日四象会校验并复制旧数据到新目录，同时保留旧目录作为备份。兼容期内仍支持 `FOURQ_PROTOTYPE_HOME`；新集成请使用 `QUADRIDAY_HOME`。

## 项目结构

```text
Package.swift
Resources/                 App 元数据与图标母版
Samples/                   Inbox 示例数据
Scripts/                   运行、打包、入队脚本
Sources/FourQuadrantCore/  模型、导入规则与持久化
Sources/Quadriday/         SwiftUI App、布局与本地化
docs/images/               GitHub 截图
```

常用开发命令：

```sh
swift build
./Scripts/run.sh
./Scripts/package-app.sh
```

当前 App 仅使用临时签名。要公开分发二进制文件，还需要正式发布身份、Developer ID 签名、Hardened Runtime、Apple 公证和发布文件校验和。

## GitHub 发布清单

- 为导入规则、数据迁移和 UI 可访问性增加自动化测试。
- 配置 Developer ID 签名和 Apple 公证。
- 通过 GitHub Releases 发布带版本号的 `.app`/`.dmg` 与校验和。
- 第一版 Release 创建后，用真实下载链接替换本清单。

## 许可证

Quadriday 使用 [Apache License 2.0](LICENSE) 开源。
