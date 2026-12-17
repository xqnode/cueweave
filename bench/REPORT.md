# 分段效果与性能 / Evaluation

2026-12-17 · Windows x64 · Node 26.13.0 · moon 0.1.20261207 · JS release

## 真实课堂 / Local course samples

固定选用两门课第一节的前 300 秒，各取一段。离线 faster-whisper small、中文、CPU int8、beam 2、逐词时间戳。原始文本与媒体保留在仓库之外，仅发布汇总。两段分别有 5 和 2 个零时长词，严格模式均拒绝。允许端点最多偏移 20 ms 后，分别调整 8 和 3 个词（含邻词）。所有方法均通过顺序、逐条文本（忽略空白）、时间不重叠和索引覆盖检查。

| Clip | Method | Cues | < 900 ms | > 20 col/s | Too wide | Terms split / found |
|---|---|---:|---:|---:|---:|---:|
| FastAPI · 1,118 tokens | Fixed | 89 | 1 | 0 | 8 | 0/1 |
| | Greedy | 87 | 2 | 0 | 0 | 0/1 |
| | Optimal | 88 | 0 | 0 | 0 | 0/1 |
| | Optimal, no glossary | 88 | 0 | 0 | 0 | 0/1 |
| LangGraph · 1,101 tokens | Fixed | 94 | 3 | 0 | 4 | 3/4 |
| | Greedy | 91 | 2 | 0 | 0 | 2/4 |
| | Optimal | 101 | 0 | 0 | 0 | 1/4 |
| | Optimal, no glossary | 101 | 0 | 0 | 0 | 1/4 |

两段合计，贪心策略有 4/178 条过短，动态规划有 0/189 条，代价是多切了 11 条。真实样本仅 5 个术语命中，开关词表均有 1 处断开。不能从中推断通用识别准确率、主观偏好或节省的剪辑时间。未做人工听评。

## 可复现实验 / Reproduction

```sh
npm run bench
node bench/run.mjs path/to/your-whisper.json
```

无参数依次运行公开 lesson、固定种子 42 的一万词和五万词混排压力样本。后两者使用同一序列的不同长度，不能算作两份独立语料。传入文件时使用上述课堂设置和固定词表。脚本只打印统计，不打印原文。计时前各预热一次，按方法顺序采样 7 次（五万词 3 次），中位数包含 JSON 解码、分段、审核和双格式序列化，不含磁盘 I/O、外层评分和识别。运行时间会受机器负载、JIT 和垃圾回收影响。

| Tokens | Method | Cues | Short | Fast | Wide | Split / found | Median ms |
|---:|---|---:|---:|---:|---:|---:|---:|
| 10,000 | Fixed | 1750 | 59 | 3 | 0 | 37/1111 | 27.77 |
| | Greedy | 1361 | 40 | 0 | 0 | 37/1111 | 26.26 |
| | Optimal | 1658 | 11 | 0 | 0 | 37/1111 | 32.45 |
| | Optimal, no glossary | 1658 | 11 | 0 | 0 | 907/1111 | 26.98 |
| 50,000 | Fixed | 8765 | 279 | 7 | 0 | 157/5556 | 165.05 |
| | Greedy | 6827 | 235 | 1 | 0 | 157/5556 | 171.98 |
| | Optimal | 8314 | 83 | 3 | 0 | 157/5556 | 414.72 |
| | Optimal, no glossary | 8314 | 83 | 3 | 0 | 4511/5556 | 343.97 |

All methods use 18 columns, 4 s maximum, 650 ms hard gaps, the same wrapping, 350 ms holds and glossary unless ablated. Fixed groups up to 18 Unicode code points without splitting a token. A group with no feasible wrap stays intact. Greedy fills the longest feasible prefix. Optimal minimizes the phrase cost before holds. On 50k tokens optimal produces fewer flashes but more fast cues than greedy and takes longer. These are engineering proxies on two private five-minute clips and reproducible synthetic fixtures, not a user study.

[Independent scorer](metrics.mjs) counts one violation per cue per metric. Terms are case-sensitive non-overlapping occurrences per unique term after whitespace removal, including substring matches, overlaps between different terms and matches spanning mandatory breaks. This deliberately measures more than the exact token-boundary glossary can protect. The public lesson splits 2/2 terms without protection and 0/2 with it. The local clips alone show no such glossary improvement.
