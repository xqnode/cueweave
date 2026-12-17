///|
#derive(FromJson)
priv struct WhisperWord {
  word : String
  start : Double
  end : Double
}

///|
#derive(FromJson)
priv struct WhisperSegment {
  words : Array[WhisperWord]?
}

///|
/// Round each absolute timestamp independently so long files do not drift.
fn transcribed_words(
  segments : Array[WhisperSegment],
) -> Result[Array[Word], String] {
  let words = []
  for i, segment in segments {
    guard segment.words is Some(tokens) && !tokens.is_empty() else {
      return Err(
        "segments[\{i}]: missing timed words. Enable word_timestamps in Whisper.",
      )
    }
    for j, t in tokens {
      if !(t.start >= 0.0 && t.start < t.end && t.end < 360000.0) {
        return Err("segments[\{i}].words[\{j}]: invalid seconds")
      }
      let start_ms = (t.start * 1000.0 + 0.5).to_int()
      let end_ms = (t.end * 1000.0 + 0.5).to_int()
      if start_ms >= end_ms {
        return Err(
          "segments[\{i}].words[\{j}]: duration collapses after rounding",
        )
      }
      words.push({ text: t.word, start_ms, end_ms, })
    }
  }
  Ok(words)
}
