///|
#derive(FromJson)
priv struct WhisperWord {
  word : String
  speaker : String?
  start : Double
  end : Double
}

///|
#derive(FromJson)
priv struct WhisperSegment {
  speaker : String?
  text : String?
  words : Array[WhisperWord]?
}

///|
fn matches_text(expected : String, words : Array[Word], first : Int32) -> Bool {
  let original = StringBuilder()
  let timed = StringBuilder()
  for c in expected {
    if !c.is_whitespace() {
      original.write_char(c)
    }
  }
  for i in first..<words.length() {
    for c in words[i].text {
      if !c.is_whitespace() {
        timed.write_char(c)
      }
    }
  }
  original.to_string() == timed.to_string()
}

///|
/// Round each absolute timestamp independently so long files do not drift.
fn transcribed_words(
  segments : Array[WhisperSegment],
  speakers : Array[String?],
  allow_repair : Bool,
) -> Result[Array[Word], String] {
  let words = []
  let mut previous_start = 0.0
  let mut previous_end = 0.0
  for i, segment in segments {
    let first = words.length()
    guard segment.words is Some(tokens) && !tokens.is_empty() else {
      return Err(
        "segments[\{i}]: missing timed words. Enable word_timestamps in Whisper.",
      )
    }
    for j, t in tokens {
      if !(t.start >= 0.0 && t.start <= t.end && t.end < 360000.0) ||
        (!allow_repair && t.start == t.end) {
        return Err("segments[\{i}].words[\{j}]: invalid seconds")
      }
      if t.start < previous_start {
        return Err("segments[\{i}].words[\{j}]: reversed start before rounding")
      }
      let start_ms = (t.start * 1000.0 + 0.5).to_int()
      // A rounded-away overlap cannot be represented in the integer
      // correction log. Refuse it even when repairs are enabled.
      if t.start < previous_end &&
        (!allow_repair || start_ms >= (previous_end * 1000.0 + 0.5).to_int()) {
        return Err("segments[\{i}].words[\{j}]: overlap before rounding")
      }
      previous_start = t.start
      previous_end = t.end
      let end_ms = (t.end * 1000.0 + 0.5).to_int()
      if !allow_repair && start_ms >= end_ms {
        return Err(
          "segments[\{i}].words[\{j}]: duration collapses after rounding",
        )
      }
      speakers.push(
        if t.speaker is Some(_) {
          t.speaker
        } else {
          segment.speaker
        },
      )
      words.push({ text: t.word, start_ms, end_ms, })
    }
    if segment.text is Some(expected) && !matches_text(expected, words, first) {
      return Err("segments[\{i}].text does not match timed words")
    }
  }
  Ok(words)
}
