///|
test "global cut leaves a readable tail rather than a one-word flash" {
  let words = timed(["甲", "乙", "丙。", "丁", "戊", "己", "庚"])
  let cues = segment(words, settings={ ..defaults(), max_ms: 2100, }).unwrap()
  assert_eq(cues.length(), 2)
  assert_eq(cues[0].limit, 3)
  assert_eq(cues[0].reason, "sentence")
  assert_eq(cues[1].start_ms, 1050)
  assert_eq(cues[1].end_ms, 2450)
}

///|
test "do not bridge silence, drop long words or accept invalid constraints" {
  let w = timed(["A", "StreamingResponse", "B"])
  w[2] = { ..w[2], start_ms: 1350, end_ms: 9000, }
  let cues = segment(w, settings={ ..defaults(), max_columns: 5, }).unwrap()
  assert_eq(cues.length(), 3)
  assert_eq(cues[1].lines[0], "StreamingResponse")
  assert_eq(cues[1].reason, "pause")
  assert_eq(cues[2].end_ms, 9000)
  assert_true(segment([], settings={ ..defaults(), max_columns: 0, }) is Err(_))
  assert_true(segment([]) == Ok([]))
}

///|
test "density excludes whitespace trimmed at the line break" {
  let settings = { max_columns: 10, max_ms: 1000, pause_ms: 650, }
  for gap in ["", " ", "  "] {
    let words : Array[Word] = [
      { text: "abcdefghij", start_ms: 0, end_ms: 500, },
      { text: gap + "klmnopqrs,", start_ms: 500, end_ms: 1000, },
      { text: "一二三四五", start_ms: 1000, end_ms: 1500, },
    ]
    let first = segment(words, settings~).unwrap()[0]
    assert_eq(first.limit, 2)
    assert_eq(first.reason, "clause")
    assert_true(first.lines == ["abcdefghij", "klmnopqrs,"])
  }
}
