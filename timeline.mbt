///|
/// Text includes any leading space from the transcriber. Times are absolute
/// integer milliseconds. One Word is an indivisible piece of dialogue.
#derive(Eq, ToJson, FromJson)
pub(all) struct Word {
  text : String
  start_ms : Int32
  end_ms : Int32
}

///|
/// Word indexes form a half-open range [first, limit).
#derive(Eq, ToJson)
pub struct Span {
  first : Int32
  limit : Int32
}

///|
fn check_word(w : Word, i : Int32, previous_end : Int32) -> String? {
  if w.text.trim().is_empty() ||
    w.text.contains("\n") ||
    w.text.contains("\r") ||
    w.text.contains("\u0000") {
    return Some("words[\{i}]: expected non-blank single-line text")
  }
  if w.start_ms < 0 || w.start_ms >= w.end_ms || w.end_ms > 359999999 {
    return Some("words[\{i}]: require 0 <= start_ms < end_ms <= 359999999")
  }
  if w.start_ms < previous_end {
    return Some("words[\{i}]: timestamps overlap or run backwards")
  }
  None
}

///|
/// Reject ambiguous input instead of sorting words and changing the transcript.
pub fn phrases(
  words : Array[Word],
  pause_ms~ : Int32 = 650,
  break_before~ : Array[Int32] = [],
) -> Result[Array[Span], String] {
  if pause_ms < 1 {
    return Err("pause_ms must be positive")
  }
  let runs = []
  let mut cut = 0
  for i, at in break_before {
    if at <= 0 || at >= words.length() || (i > 0 && at <= break_before[i - 1]) {
      return Err(
        "break_before requires ascending, unique interior word indexes",
      )
    }
  }
  let mut first = 0
  let mut previous_end = 0
  for i, word in words {
    if check_word(word, i, previous_end) is Some(message) {
      return Err(message)
    }
    let forced = cut < break_before.length() && break_before[cut] == i
    if forced {
      cut += 1
    }
    if i > 0 && (forced || word.start_ms - previous_end >= pause_ms) {
      runs.push({ first, limit: i, })
      first = i
    }
    previous_end = word.end_ms
  }
  if first < words.length() {
    runs.push({ first, limit: words.length(), })
  }
  Ok(runs)
}
