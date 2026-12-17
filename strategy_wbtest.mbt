///|
test "speaker changes beat glossary and survive index packing" {
  let w = timed(["Fast", "API", " Spring", " AI", " ok"])
  for strategy in ["fixed", "greedy", "optimal"] {
    let cues = segment(
      w,
      terms=["FastAPI", "Spring AI"],
      break_before=[3],
      strategy~,
    ).unwrap()
    assert_eq(cues.length(), 2)
    assert_eq(cues[0].reason, "speaker")
    assert_eq(cues[0].limit, 3)
    assert_eq(cues[1].lines[0], "AI ok")
  }
  for bad in [[0], [5], [1, 1], [2, 1]] {
    assert_true(segment(w, break_before=bad) is Err(_))
  }
  assert_true(segment(w, strategy="unknown") is Err(_))
}

///|
test "baseline cuts are explicit and observably different" {
  let w = timed([
    "先", "登录", "账号。", "再", "打开", "控制", "台。",
  ])
  let cfg = { ..defaults(), max_ms: 2100, }
  assert_eq(segment(w, settings=cfg, strategy="greedy").unwrap()[0].limit, 6)
  assert_eq(segment(w, settings=cfg).unwrap()[0].limit, 3)
  let c = compose(w, settings={ ..cfg, max_columns: 6, }, strategy="fixed").unwrap()
  assert_eq(c.cues[0].limit, 3)
  assert_true(c.cues[0].lines == ["先登录", "账号。"])
}
