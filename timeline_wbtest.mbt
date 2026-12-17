///|
test "pause exactly at threshold splits, touching words stay together" {
  let words : Array[Word] = [
    { text: "输入", start_ms: 0, end_ms: 210, },
    { text: " query", start_ms: 210, end_ms: 650, },
    { text: "看结果", start_ms: 1300, end_ms: 2080, },
  ]
  assert_true(
    phrases(words) == Ok([{ first: 0, limit: 2, }, { first: 2, limit: 3, }]),
  )
  assert_true(phrases(words, pause_ms=651) == Ok([{ first: 0, limit: 3, }]))
  assert_true(phrases([]) == Ok([]))
}

///|
test "invalid words fail before processing" {
  let a : Word = { text: "A", start_ms: 1, end_ms: 10, }
  for
    b in [
      { ..a, start_ms: 0, },
      { ..a, end_ms: 1, },
      { ..a, text: "\n", },
      { ..a, text: "  ", },
    ] {
    assert_true(phrases([a, b]) is Err(_))
  }
  assert_true(phrases([a], pause_ms=0) is Err(_))
}
