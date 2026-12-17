///|
/// A timed text block with legal line breaks between its parts.
/// Parts have no individual timestamps. Intervals are immutable.
#derive(FromJson)
pub(all) struct Block {
  start_ms : Int32
  end_ms : Int32
  parts : Array[String]
}

///|
/// SRT has no word times. Reformat inside a block without inventing any.
/// If no split fits, preserve the entire block and let the audit flag it.
pub fn reflow(
  blocks : Array[Block],
  settings~ : Settings = defaults(),
  terms~ : Array[String] = [],
) -> Result[Plan, String] {
  guard !blocks.is_empty() else { return Err("Empty subtitle file") }
  if segment([], settings~, terms~) is Err(e) {
    return Err(e)
  }
  let cues = []
  let mut previous = 0
  for i, b in blocks {
    if b.parts.is_empty() {
      return Err("empty block")
    }
    let pieces : Array[Word] = b.parts.map(t => {
      text: t,
      start_ms: b.start_ms,
      end_ms: b.end_ms,
    })
    for w in pieces {
      if check_word(w, i, previous) is Some(e) {
        return Err(e)
      }
    }
    let (packed, _) = group_terms(
      pieces,
      [{ first: 0, limit: pieces.length(), }],
      terms,
    )
    let lines = match wrap_text(packed, settings.max_columns) {
      Some(lines) => lines
      None => [line(packed, 0, packed.length())]
    }
    cues.push({
      first: i,
      limit: i + 1,
      start_ms: b.start_ms,
      end_ms: b.end_ms,
      lines,
      reason: "locked",
    })
    previous = b.end_ms
  }
  audit(cues, settings, 0, None)
}
