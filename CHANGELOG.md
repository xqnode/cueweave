# CueWeave changes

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
