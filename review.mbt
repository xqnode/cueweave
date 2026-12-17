///|
/// Cue indexes in the review list are one-based, matching SRT numbering.
#derive(Eq, ToJson)
pub struct Finding {
  cue : Int32
  code : String
  observed : Int32
  target : Int32
}

///|
#derive(ToJson)
pub struct Plan {
  cues : Array[Cue]
  review : Array[Finding]
}

///|
/// Extend a short caption only into genuinely unoccupied time. Without
/// an explicit media end the final word is the last available timestamp.
pub fn compose(
  words : Array[Word],
  settings~ : Settings = defaults(),
  terms~ : Array[String] = [],
  hold_ms~ : Int32 = 350,
  media_end_ms~ : Int32? = None,
  strategy~ : String = "optimal",
  break_before~ : Array[Int32] = [],
) -> Result[Plan, String] {
  if hold_ms < 0 || hold_ms > 60000 {
    return Err("hold_ms must be 0..60000")
  }
  let cues = match segment(words, settings~, terms~, strategy~, break_before~) {
    Err(e) => return Err(e)
    Ok(c) => c
  }
  audit(cues, settings, hold_ms, media_end_ms)
}

///|
fn audit(
  cues : Array[Cue],
  settings : Settings,
  hold_ms : Int32,
  media_end_ms : Int32?,
) -> Result[Plan, String] {
  let last = if cues.is_empty() { 0 } else { cues[cues.length() - 1].end_ms }
  let end = media_end_ms.unwrap_or(last)
  if end < last || end > 359999999 {
    return Err("media_end_ms outside the usable timeline")
  }
  let review = []
  for i, c in cues {
    let next = if i + 1 < cues.length() { cues[i + 1].start_ms } else { end }
    let mut width = 0
    let mut total = 0
    for text in c.lines {
      let w = columns(text)
      width = width.max(w)
      total += w
    }
    let need = total.min(1200) * 50
    let desired = need.max(900).min(settings.max_ms)
    let stop = (c.start_ms + desired)
      .min(next)
      .min(c.end_ms + hold_ms)
      .max(c.end_ms)
    cues[i] = { ..c, end_ms: stop, }
    let duration = stop - c.start_ms
    if width > settings.max_columns {
      review.push({
        cue: i + 1,
        code: "wide_line",
        observed: width,
        target: settings.max_columns,
      })
    }
    if duration < 900 {
      review.push({
        cue: i + 1,
        code: "short_ms",
        observed: duration,
        target: 900,
      })
    }
    if duration > settings.max_ms {
      review.push({
        cue: i + 1,
        code: "long_ms",
        observed: duration,
        target: settings.max_ms,
      })
    }
    if total.to_int64() * 1000L > duration.to_int64() * 20L {
      let rate = ((total.to_int64() * 1000L + duration.to_int64() - 1L) /
      duration.to_int64()).min(2147483647L)
      review.push({
        cue: i + 1,
        code: "fast_columns_per_second",
        observed: rate.to_int(),
        target: 20,
      })
    }
  }
  Ok({ cues, review, })
}
