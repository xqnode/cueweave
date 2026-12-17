///|
/// Forward baselines share durations, source boundaries and glossary with
/// the optimal planner. Fixed uses a count of Unicode code points per cue,
/// greedy takes the longest prefix fitting two display lines.
fn forward_plan(
  words : Array[Word],
  m : Metrics,
  run : Span,
  cfg : Settings,
  out : Array[Cue],
  strategy : String,
) -> Unit {
  let mut i = run.first
  while i < run.limit {
    let mut j = i
    let mut split = i
    let mut count = 0
    while j < run.limit {
      if j > i && words[j].end_ms - words[i].start_ms > cfg.max_ms {
        break
      }
      if strategy == "fixed" {
        for _ in words[j].text {
          count += 1
        }
        if j > i && count > cfg.max_columns {
          break
        }
        split = j + 1
      } else {
        guard m.wrap(i, j + 1, cfg.max_columns) is Some(k) else { break }
        split = k
      }
      j += 1
    }
    // Give the count-based baseline the same two-line layout engine.
    // If no split fits, keep its fixed cue and report the overflow.
    if strategy == "fixed" {
      split = m.wrap(i, j, cfg.max_columns).unwrap_or(j)
    }
    let lines = [line(words, i, split)]
    if split < j {
      lines.push(line(words, split, j))
    }
    out.push({
      first: i,
      limit: j,
      start_ms: words[i].start_ms,
      end_ms: words[j - 1].end_ms,
      lines,
      reason: if j == words.length() {
        "end"
      } else if j == run.limit {
        "pause"
      } else {
        strategy
      },
    })
    i = j
  }
}
