///|
test "locked captions keep their original times and report unbreakable overflow" {
  let blocks : Array[Block] = [
    { parts: ["Hello", " world"], start_ms: 0, end_ms: 450, },
    { parts: ["Fast", "API"], start_ms: 500, end_ms: 1600, },
  ]
  let p = reflow(blocks, settings={ ..defaults(), max_columns: 5, }, terms=[
    "FastAPI",
  ]).unwrap()
  assert_true(p.cues[0].lines == ["Hello", "world"])
  assert_eq(p.cues[0].end_ms, 450)
  assert_eq(p.cues[1].lines[0], "FastAPI")
  assert_true(p.review.any(r => r.code == "wide_line"))
  assert_true(reflow([blocks[1], blocks[0]]) is Err(_))
  assert_true(reflow([]) is Err(_))
}
