///|
/// Defaults are editing preferences. A single word may exceed either limit.
#derive(ToJson, FromJson)
pub(all) struct Settings {
  max_columns : Int32
  max_ms : Int32
  pause_ms : Int32
}

///|
pub fn defaults() -> Settings {
  { max_columns: 32, max_ms: 5000, pause_ms: 650, }
}

///|
#derive(Eq, ToJson)
pub struct Cue {
  first : Int32
  limit : Int32
  start_ms : Int32
  end_ms : Int32
  lines : Array[String]
  reason : String
}

///|
fn boundary_cost(
  words : Array[Word],
  m : Metrics,
  j : Int32,
  end : Int32,
) -> (Int32, String) {
  if j == end {
    return (0, if j == words.length() { "end" } else { "pause" })
  }
  if m.bad_break[j] {
    return (350, "forced")
  }
  if m.full_stop[j - 1] {
    return (0, "sentence")
  }
  let gap = words[j].start_ms - words[j - 1].end_ms
  if gap >= 250 {
    return (10, "breath")
  }
  if m.comma[j - 1] {
    return (18, "clause")
  }
  (65, "fit")
}

///|
/// Backward dynamic programming: cost[i] is the best cost from i to
/// the end of this phrase. On ties prefer the longer first cue.
fn plan(
  words : Array[Word],
  m : Metrics,
  run : Span,
  cfg : Settings,
  out : Array[Cue],
) -> Unit {
  let n = run.limit - run.first
  let costs = Array::make(n + 1, 0L)
  let next = Array::make(n, 0)
  let split = Array::make(n, 0)
  for t in 0..<n {
    let i = run.limit - 1 - t
    let a = i - run.first
    for j in (i + 1)..<(run.limit + 1) {
      let duration = words[j - 1].end_ms - words[i].start_ms
      if j > i + 1 && (duration > cfg.max_ms || j - i > cfg.max_columns * 2) {
        break
      }
      guard m.wrap(i, j, cfg.max_columns) is Some(k) else { break }
      let (boundary, _) = boundary_cost(words, m, j, run.limit)
      let flash = (900 - duration).max(0) / 5
      let density = if m.width(i, j) > 200 || m.width(i, j) * 50 > duration {
        50
      } else {
        0
      }
      let two = if k < j { 12 } else { 0 }
      let cost = (36 + boundary + flash + density + two).to_int64() +
        costs[j - run.first]
      if next[a] == 0 || cost <= costs[a] {
        next[a] = j
        split[a] = k
        costs[a] = cost
      }
    }
  }
  let mut i = run.first
  while i < run.limit {
    let j = next[i - run.first]
    let k = split[i - run.first]
    let (_, reason) = boundary_cost(words, m, j, run.limit)
    let lines = [line(words, i, k)]
    if k < j {
      lines.push(line(words, k, j))
    }
    out.push({
      first: i,
      limit: j,
      start_ms: words[i].start_ms,
      end_ms: words[j - 1].end_ms,
      lines,
      reason,
    })
    i = j
  }
}

///|
/// Cover every word exactly once. Never borrow time from the next speaker.
pub fn segment(
  words : Array[Word],
  settings~ : Settings = defaults(),
  terms~ : Array[String] = [],
) -> Result[Array[Cue], String] {
  if settings.max_columns < 2 || settings.max_columns > 100 {
    return Err("max_columns must be 2..100")
  }
  if settings.max_ms < 1 || settings.max_ms > 60000 {
    return Err("max_ms must be 1..60000")
  }
  let runs = match phrases(words, pause_ms=settings.pause_ms) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  if terms.any(t => t.trim().is_empty() || t.length() > 128) {
    return Err("terms must be non-blank and at most 128 UTF-16 units")
  }
  if !terms.is_empty() {
    let (packed, index) = group_terms(words, runs, terms)
    return match segment(packed, settings~) {
      Err(e) => Err(e)
      Ok(cues) =>
        Ok(
          cues.map(c => { ..c, first: index[c.first], limit: index[c.limit], }),
        )
    }
  }
  let m = measure(words)
  let out = []
  for run in runs {
    plan(words, m, run, settings, out)
  }
  Ok(out)
}
