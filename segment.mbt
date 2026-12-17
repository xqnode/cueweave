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
      // Each rendered line trims its own outer whitespace.
      let visible = m.width(i, k) + (if k < j { m.width(k, j) } else { 0 })
      let density = if visible > duration / 50 { 50 } else { 0 }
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
  break_before~ : Array[Int32] = [],
  strategy~ : String = "optimal",
) -> Result[Array[Cue], String] {
  if strategy != "optimal" && strategy != "greedy" && strategy != "fixed" {
    return Err("strategy must be optimal, greedy or fixed")
  }
  if settings.max_columns < 2 || settings.max_columns > 100 {
    return Err("max_columns must be 2..100")
  }
  if settings.max_ms < 1 || settings.max_ms > 60000 {
    return Err("max_ms must be 1..60000")
  }
  let runs = match phrases(words, pause_ms=settings.pause_ms, break_before~) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  if terms.any(t => t.trim().is_empty() || t.length() > 128) {
    return Err("terms must be non-blank and at most 128 UTF-16 units")
  }
  let (packed, index) = if terms.is_empty() {
    (words, Array::makei(words.length() + 1, i => i))
  } else {
    group_terms(words, runs, terms)
  }
  let m = measure(packed)
  let out = []
  let mut first = 0
  let mut cut = 0
  for run in runs {
    let mut limit = first
    while index[limit] < run.limit {
      limit += 1
    }
    let span : Span = { first, limit, }
    if strategy == "optimal" {
      plan(packed, m, span, settings, out)
    } else {
      forward_plan(packed, m, span, settings, out, strategy)
    }
    if cut < break_before.length() && run.limit == break_before[cut] {
      let last = out.length() - 1
      out[last] = { ..out[last], reason: "speaker", }
      cut += 1
    }
    first = limit
  }
  Ok(out.map(c => { ..c, first: index[c.first], limit: index[c.limit], }))
}
