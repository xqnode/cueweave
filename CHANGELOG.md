# CueWeave changes

## 0.2.1 · 2026-12-17

[在线工作台 / Studio](https://xqnode.github.io/cueweave/) · [使用说明](https://github.com/xqnode/cueweave/blob/v0.2.1/README.md) · [English](https://github.com/xqnode/cueweave/blob/v0.2.1/README.en.md)

- 工作台选择新文件时立即清空旧预览并暂停下载。导入失败后，之前的设置更新不会再覆盖错误提示。
- Whisper 在毫秒舍入前检查词的起点顺序。即使开启时间修复，也会拒绝跨段倒序。
- CLI 和工作台在套用预设前检查输入配置，避免忽略缺失字段或无效的修复范围。
- 双行字幕按实际显示的列数计算阅读负担，去掉换行处被裁掉的空格。
- 词表保护带括号的技术词，如 `call()` 和 `arr[]`，同时保留紧随其后的句读。
- 自带样本的基准测试统一使用 350 毫秒的延长上限，与报告的实验条件一致。

This patch prevents stale downloads after failed imports, rejects reversed Whisper starts and invalid preset inputs, and improves line scoring and glossary matching. Custom benchmarks now use the documented 350 ms hold limit.

下载并解压 `cueweave-cli-v0.2.1.zip`，在包含 `cli.mjs` 的目录中使用 Node.js 24+ 运行示例。

```sh
node cli.mjs examples/lesson.json output/demo
```

## 0.2.0 · 2026-12-17

[在线工作台 / Studio](https://xqnode.github.io/cueweave/) · [快速开始](https://github.com/xqnode/cueweave#跑通示例) · [English](https://github.com/xqnode/cueweave/blob/main/README.en.md)

- 在浏览器本地比较分段和换行，导入视频定位复查项，下载 SRT、WebVTT 和 JSON。支持横竖屏预设。
- 新增说话人切换、可选时间修复、锁定时间码的纯文本 SRT 重排，以及可复现的三策略对照。
- 严格校验默认保留。使用修复模式时请检查 plan.json 中的 corrections。严格模式现在也会在发生修复时返回 2。
- 工程验证新增 MoonBit 独立调用示例、覆盖率门槛、Chrome 桌面与窄屏回归和持续部署。
- [实测报告](https://github.com/xqnode/cueweave/blob/main/bench/REPORT.md) 包含合成样本和两段课堂转写的汇总。原始课堂数据未随项目发布。

The CLI bundle contains the compiled engine and the shared input adapter. Unzip it and run `node cli.mjs examples/lesson.json output/demo` with Node.js 24+. No compiler or npm installation is needed for this bundle. To build the library or web app, use the source archive. The engine does not transcribe audio.

## 0.1.0 · Initial source prototype

Word-timed input, two-line layout, glossary packing, backward planning, quality findings, SRT/WebVTT and CLI.
