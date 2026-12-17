# CueWeave

[在线试用](https://xqnode.github.io/cueweave/) · [English](README.en.md) · [算法与实测](bench/REPORT.md) · [版本记录](CHANGELOG.md)

[![Checks](https://github.com/xqnode/cueweave/actions/workflows/check.yml/badge.svg)](https://github.com/xqnode/cueweave/actions/workflows/check.yml)
[![License](https://img.shields.io/badge/license-MIT-2558cf)](LICENSE)

把「Fast」和「API」放回同一行，让一句话的最后一个词有时间读完。

从带时间戳的逐词转写生成双行字幕。MoonBit 负责校验、术语匹配、分段、排版、质量检查和字幕编码。Node.js 负责读写本地文件和显示复查结果。运行时无需联网、API 密钥或第三方 npm 包。

打开[字幕工作台](https://xqnode.github.io/cueweave/)，切换「基准」和「优化后」，点击时间轴第 3 条查看仍需复查的短字幕。可以导入本地视频对齐播放。网页只在浏览器内读取文件，字幕输入限 8 MiB，长文件建议用 CLI。导出始终使用优化结果。网页切换对比同时改变了分段策略和词表，单项效果见[独立对照](bench/REPORT.md)。

[![同一时刻，左侧拆开 FastAPI，右侧保持完整](docs/studio.png)](https://xqnode.github.io/cueweave/)

## 实测与取舍

| 输入 | 固定字数 | 贪心 | 动态规划 |
|---|---:|---:|---:|
| 两段真实课程共 10 分钟，过短条数 / 总条数 | 4/183 | 4/178 | 0/189 |
| 10,000 个模拟词，过短条数 / 总条数 | 59/1750 | 40/1361 | 11/1658 |

过短指显示不足 900 毫秒。动态规划在这两段课程上减少了短字幕，但比贪心多切出 11 条。五万词压力测试中贪心速度更快，阅读过快的条数也更少。未测试主观观看偏好。[方法、限制、原始计数](bench/REPORT.md)

## 跑通示例

安装 [MoonBit](https://www.moonbitlang.com/download/) 和 [Node.js](https://nodejs.org/) 24+。从源码运行，无需 npm install。

```sh
git clone https://github.com/xqnode/cueweave.git
cd cueweave
moon build --target js --release
node cli.mjs examples/lesson.json output/demo
node cli.mjs examples/locked.srt output/portrait --portrait
moon run examples/consumer
```

[示例](examples/lesson.json)是为测试手写的模拟转写。它把「Fast」和「API」分成两个词。生成的第一条字幕如下。

```text
1
00:00:00,080 --> 00:00:02,520
我们先用 FastAPI
写一个接口。
```

最后一句「注意返回值。」的原始时长只有 470 毫秒。程序给它多留 350 毫秒后仍低于 900 毫秒，因此会在复查清单里标出第 3 条。第一次运行会创建以下文件。

| 文件 | 用途 |
| --- | --- |
| captions.srt | 编号字幕 |
| captions.vtt | 网页播放器字幕 |
| review.txt | 带时间码、字幕原文、实测值和建议值的中文复查清单 |
| plan.json | 每条字幕的词索引、时间、行、结束原因和复查项 |

每次指定一个新目录，已有目录会被拒绝。追加 `--strict` 可用于批处理。退出码 0 表示导出成功，1 表示输入、构建或文件错误，2 表示严格模式下已导出且有复查项。磁盘写入中断可能留下不完整目录。先核对退出码再使用文件。

### SRT 重排

UTF-8 纯文本 SRT 保留每条的起止时刻和顺序，重新编号并在段内换行。行内标签按普通文本处理，不保留样式。原行间通常合并为空格，相邻汉字间不加空格。单条内容放不下时原文单行保留并报警。横屏 `--landscape` 为 32 列，竖屏 `--portrait` 为 18 列。SRT 不支持时间修复。CLI 的 `--strict` 也会在时间有调整时返回 2。

## 换成自己的转写

支持 UTF-8 JSON。Whisper 输入需要启用逐词时间戳，每段都有非空的 `segments[].words`，其中 `word` 为原文，`start` 和 `end` 为绝对秒数。可选的段落和全文 `text` 与逐词文本忽略空白后必须一致。缺失参考文本时无法判断识别器是否漏词。识别器的段落边界不强制换字幕。

也可直接传整数毫秒，两种格式选一种。下面的配置字段也适用于 Whisper 输入。

```json
{
  "words": [
    {"text":"调用", "start_ms":0, "end_ms":410},
    {"text":" Fast", "start_ms":420, "end_ms":800},
    {"text":"API。", "start_ms":800, "end_ms":1200}
  ],
  "terms":["FastAPI"],
  "settings":{"max_columns":32,"max_ms":5000,"pause_ms":650},
  "hold_ms":350,
  "media_end_ms":1400
}
```

- 词必须按时间排列，不能重叠、倒序、空白或跨行。时间范围为 0 到 359999999 毫秒。秒数按绝对位置四舍五入，舍入后时长为零会报错。英文词之间的空格需要输入保留，输出只裁去行首行尾空白。
- `settings` 可以整体省略，提供时须含上述三项。单行宽度范围为 2 到 100 列，时长上限为 1 到 60000 毫秒，停顿阈值为正整数。示例使用默认值。请核对字段名，多余的 JSON 字段可能被忽略。
- `terms` 默认空，按大小写和内部空白匹配，单项不超过 128 个 UTF-16 代码单元。优先选更长的跨词匹配，允许常见外围句读，保留标点。词或术语单独超宽、超时会保留并标记。
- `hold_ms` 为最多可延长的毫秒数，默认 350，可设 0 到 60000。延长不能进入下一条字幕。若未提供 `media_end_ms`，末词结束时间就是可用时间的终点。

- 词或 Whisper 段可附字符串 `speaker`。词标签优先，标签变化时强制切分，包括有标签与无标签的切换。也可单独用 `break_before` 指定从 0 开始、严格递增的内部词索引。两种标注不要混用。
- `--repair` 允许端点最多调整 20 毫秒，JSON 的 `repair_ms` 可设 1 到 100，默认 0 关闭。按末词终点向前分配时间，每词至少 1 毫秒。起点倒序、超限或空间不足仍报错。校正仅修复数值约束，不能恢复实际发音时间，`plan.json` 的 `corrections` 记录每个修改的前后值。
- `strategy` 可选 `optimal`（默认）、`greedy` 和 `fixed`。三种策略的对照命令为 `npm run bench`。网页只接受 optimal。秒数舍入会掩盖的原始重叠即使在修复模式下也会被拒绝。

## 怎样决定在哪里切

```mermaid
flowchart LR
  W[逐词时间戳] --> V[校验与可选修复] --> P[停顿及说话人边界] --> T[术语合并与索引映射]
  T --> D[片段内最小代价分段] --> H[有限延长]
  S[SRT] --> L[锁定时间段内重排]
  H --> Q[质量复查]
  L --> Q
  Q --> O[SRT / VTT / JSON]
```

例如 7 个词各 350 毫秒，单条上限 2100 毫秒。贪心先塞下 6 个，最后一个只有 350 毫秒。动态规划可以在句号处切成 3 + 4，得到 1050 和 1400 毫秒。[可执行反例](strategy_wbtest.mbt)

1. 先按停顿切成独立片段，在片段内合并受保护的词并保存原始位置。
2. 从片段末尾向前计算。每个位置尝试一行或两行可容纳的候选字幕，计入过短、过密、不自然断点和双行的代价，再加上后续字幕的最低代价。总成本相同时优先较长的首条。两行尽量等宽，并避免把句末标点放到下一行开头。
3. 用剩余静音补足阅读时间，标记不足 900 毫秒、超过每秒 20 列以及超宽、超时的问题。每个阈值都是启发式偏好。汉字通常计两列，拉丁字母通常计一列，复杂 emoji 和比例字体可能有偏差。
4. `plan.json` 中 `[first, limit)` 是原始词数组从零开始的左闭右开区间，Whisper 按段依次展平。`review[].cue` 从 1 开始，与 SRT 一致。`reason` 表示结束原因，包括 end、pause、sentence、breath、clause、fit 和 forced。

额外的结束原因有 speaker、fixed、greedy 和 locked。SRT 索引对应原字幕段。程序不执行语音识别或说话人识别。SRT 与 VTT 转义尖括号和 &，部分 SRT 播放器对实体的支持有差异。用于成片前应在目标播放器核对。

## 在 MoonBit 生态中的位置

| 需求 | 对应项目及文档 |
| --- | --- |
| 解析、平移、缩放已有 SRT / WebVTT | [mbt-subtitle](https://mooncakes.io/docs/Mr-Houjie/mbt-subtitle) · MIT |
| 纯文本按预设语速估算时间 | [txt2srt](https://mooncakes.io/docs/angela/txt2srt@0.1.0) · Apache-2.0 |
| 从逐词时间决定字幕边界、保护词表、回查原词与修复记录 | CueWeave · MIT |

前两个项目仅用于核对公开功能定位，未移植其代码，未进行跨项目性能排名。

## 开发和复验

```sh
npm test
moon coverage clean
moon test --enable-coverage
moon coverage report -f summary
npm run bench
npm run site
```

用本地静态服务器打开 `_build/site`，例如 `python -m http.server 8080 --bind 127.0.0.1 --directory _build/site`。可选浏览器回归需要 Chrome 和 Playwright 1.59.1，见 [CI 命令](.github/workflows/check.yml)。

无需 npm install。命令依次检查格式、类型、MoonBit 默认目标和 JS 目标、发行构建、CLI 文件读写以及分段回归。Windows PowerShell 如限制执行 npm.ps1，可用 `npm.cmd test`。

在 [MoonBit 示例](examples/consumer/main.mbt) 中调用 `compose` 可获得字幕及复查项，再调用 `plan.srt()` 或 `plan.vtt()`。已有分段可调用 `reflow`，独立修复可调用 `repair`。JS 模块导出 `render(source)`，传入 JSON 字符串，返回包含 plan、corrections、srt、vtt 或 error 的 JSON 字符串。

## 许可与开发说明

MoonBit 模块名为 `xqnode/cueweave`。请从本仓库源码构建。项目采用 [MIT 许可证](LICENSE)，实现和测试使用了 Codex 辅助。
