///|
test "borrow silence but never overlap the next word or guess audio length" {
  let w = timed(["你", "好"])
  w[1] = { ..w[1], start_ms: 600, end_ms: 950, }
  let p = compose(w, settings={ ..defaults(), pause_ms: 200, }).unwrap()
  assert_eq(p.cues[0].end_ms, 600)
  assert_eq(p.cues[1].end_ms, 950)
  assert_eq(p.review.length(), 2)
  let p = compose(
    w,
    settings={ ..defaults(), pause_ms: 200, },
    media_end_ms=Some(2000),
    hold_ms=600,
  ).unwrap()
  assert_eq(p.cues[1].end_ms, 1500)
  assert_eq(p.review.length(), 1)
  assert_true(compose(w, media_end_ms=Some(949)) is Err(_))
}

///|
test "report width and speed rather than deleting a protected word" {
  let p = compose(
    timed(["Streaming", "Response"]),
    terms=["StreamingResponse"],
    settings={ ..defaults(), max_columns: 10, },
  ).unwrap()
  assert_true(
    p.review.map(f => f.code) ==
    ["wide_line", "short_ms", "fast_columns_per_second"],
  )
  assert_eq(p.review[0].observed, 17)
  assert_eq(p.review[2].observed, 25)
}
