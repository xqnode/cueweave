# CueWeave

[Try the studio](https://xqnode.github.io/cueweave/) · [中文](README.md) · [Benchmark](bench/REPORT.md) · [Release notes](CHANGELOG.md)

[![Checks](https://github.com/xqnode/cueweave/actions/workflows/check.yml/badge.svg)](https://github.com/xqnode/cueweave/actions/workflows/check.yml)

Turn word timestamps into captions that respect speaker turns and technical terms. The MoonBit engine plans cue boundaries across a phrase, fits up to two lines and explains what still needs attention. Plain SRT can be reflowed without changing the clock.

[![Browser preview and side-by-side comparison](docs/studio.png)](https://xqnode.github.io/cueweave/)

## Try it

In the Chinese-language studio click the two boxes below the preview to switch between the greedy baseline without a glossary and the optimized track. The example protects FastAPI and Spring AI. Click a timeline row to seek. Import a local JSON or SRT file (8 MiB maximum), optionally preview a video from disk, then download SRT, VTT or a JSON review report. The studio processes files locally and only exports the optimal track. Playback previews the text, not exact font metrics in your destination player.

For offline use install [MoonBit](https://www.moonbitlang.com/download/) and Node.js 24+. No npm install is needed for the library, CLI or benchmarks.

```sh
git clone https://github.com/xqnode/cueweave.git
cd cueweave
moon build --target js --release
node cli.mjs examples/lesson.json output/demo
node cli.mjs examples/locked.srt output/portrait --portrait
moon run examples/consumer
```

Every export requires a **new directory**. Read `review.txt` for the timecodes and `plan.json` for the source mapping, reasons and any corrections. With `--strict` exit code 2 means files were written and need review. Code 1 signals failure, including partial disk writes. Code 0 means a successful export, possibly with warnings unless strict mode is on.

## Input

```json
{
  "words": [
    {"text":"Use","start_ms":0,"end_ms":380,"speaker":"A"},
    {"text":" Fast","start_ms":400,"end_ms":730,"speaker":"A"},
    {"text":"API.","start_ms":730,"end_ms":1200,"speaker":"A"}
  ],
  "terms":["FastAPI"],
  "settings":{"max_columns":32,"max_ms":5000,"pause_ms":650},
  "hold_ms":350
}
```

- Alternatively use [Whisper segments](examples/lesson.json) with absolute seconds in `segments[].words[].start/end` and `word` text. Optional transcript and segment text must match timed words ignoring whitespace. Empty words, invalid timing, duplicate keys and ambiguous sources fail validation. Keep spaces on English tokens. Times must fit in 0–359999999 ms.
- Optional string `speaker` labels can be on words or segments. Changes break cues, even across glossary terms. Alternatively set `break_before` to ascending interior word indexes, starting at zero for the first word. Index 0 cannot be a break. The engine does not recognize speech or speakers.
- Omit settings or provide all three. Columns 2–100, max duration 1–60000 ms, positive pause threshold. Approximate widths count most CJK characters twice. `--landscape` and `--portrait` override the width to 32 or 18. The glossary is case-sensitive, up to 128 UTF-16 units per term. It matches whole token spans with common surrounding punctuation. A single oversized term survives with a warning.
- Reading time can extend by `hold_ms` (0–60000), capped by the next cue or explicit `media_end_ms`. Without a media end the last word ends the timeline.
- Repair is off by default. `--repair` permits up to 20 ms change per endpoint. Alternatively set `repair_ms` to 1–100. The engine reserves 1 ms per word, working backwards from the last end. Reversed starts, impossible durations, excessive shifts and raw overlaps lost in rounding are rejected. Inspect `corrections` before use. Numerical adjustments cannot reconstruct speech timing.
- The CLI accepts `strategy` values `optimal` (default), `greedy` and `fixed`. The studio rejects alternative strategies on import. Plain UTF-8 SRT keeps each time range and normalizes numbering and line breaks. Markup is treated as text. An impossible fit stays on one line with a warning. Some players display escaped SRT entities literally.
- Cue indexes `[first,limit)` refer to flattened words or SRT blocks. Review items use one-based cue numbers. Thresholds include 900 ms minimum and 20 columns per second. Formatting and readability scores are heuristics.

## How it works

For each position the planner minimizes local break, speed, short-duration and line-count penalties plus the optimal cost of the remaining phrase. Ties prefer the longer first cue. Timings are extended only after segmentation. With seven 350 ms words and a 2100 ms limit, greedy fits six and leaves 350 ms. A sentence break at word three yields 1050 and 1400 ms instead. [Test](strategy_wbtest.mbt)

A ten-minute sample from two courses yielded 0/189 short cues versus 4/178 for greedy. No glossary gain was observed on those two clips. The [report](bench/REPORT.md) includes negative results and the reproducible synthetic comparison. See [related tools](README.md#在-moonbit-生态中的位置) for existing subtitle parsing and text-to-timing workflows.

## Integrate and verify

Use `compose` for timed words, `repair` for bounded corrections, `reflow` for fixed blocks and `Plan::srt` or `Plan::vtt` for rendering. [Public API consumer](examples/consumer/main.mbt). The JavaScript build exports `render(jsonString)` returning JSON with plan, corrections, srt and vtt or an error.

```sh
npm test
moon coverage clean
moon test --enable-coverage
moon coverage report -f summary
npm run bench
npm run site
python -m http.server 8080 --bind 127.0.0.1 --directory _build/site
```

Browser tests use Chrome and Playwright 1.59.1 separately, as shown in [CI](.github/workflows/check.yml). [MIT](LICENSE). Implementation and tests were developed with Codex assistance.
