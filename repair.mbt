///|
#derive(ToJson)
pub struct Correction {
  index : Int32
  before : Word
  after : Word
}

///|
/// Project intervals backwards into the space before the next word.
/// Keep the last end fixed. Reserve at least one millisecond per word
/// at the origin and reject impossible timelines instead of deleting text.
pub fn repair(
  words : Array[Word],
  tolerance_ms : Int32,
) -> Result[(Array[Word], Array[Correction]), String] {
  if tolerance_ms < 1 || tolerance_ms > 100 {
    return Err("repair_ms must be 1..100 or 0 to disable")
  }
  let fixed = words.copy()
  let mut until = if words.is_empty() {
    0
  } else {
    words[words.length() - 1].end_ms
  }
  if until < words.length() {
    return Err("Not enough timeline for all words")
  }
  for k in 0..<words.length() {
    let i = words.length() - 1 - k
    let w = words[i]
    if w.start_ms < 0 ||
      w.end_ms < w.start_ms ||
      w.end_ms > 359999999 ||
      (i > 0 && w.start_ms < words[i - 1].start_ms) {
      return Err("words[\{i}]: cannot repair reversed or invalid timestamps")
    }
    let end_ms = w.end_ms.max(i + 1).min(until)
    let start_ms = w.start_ms.max(i).min(end_ms - 1)
    if (w.start_ms - start_ms).abs() > tolerance_ms ||
      (w.end_ms - end_ms).abs() > tolerance_ms {
      return Err("words[\{i}]: adjustment exceeds repair_ms")
    }
    fixed[i] = { ..w, start_ms, end_ms, }
    until = start_ms
  }
  let changes = []
  for i, w in words {
    if w != fixed[i] {
      changes.push({ index: i, before: w, after: fixed[i], })
    }
  }
  Ok((fixed, changes))
}
