///|
test "longest glossary match holds across ASR tokens without renumbering the source" {
  let cfg = { ..defaults(), max_columns: 8, }
  let w = timed(["使用", " Fast", "API", " CLI", "吧"])
  let cues = segment(w, settings=cfg, terms=["FastAPI", " FastAPI CLI "]).unwrap()
  assert_eq(cues.length(), 3)
  assert_eq(cues[1].lines[0], "FastAPI CLI")
  assert_eq(cues[1].first, 1)
  assert_eq(cues[1].limit, 4)
  assert_eq(cues[2].first, 4)
}

///|
test "silence has priority over the glossary" {
  let w = timed(["Lang", "Graph"])
  w[1] = { ..w[1], start_ms: 1500, end_ms: 1950, }
  assert_eq(segment(w, terms=["LangGraph"]).unwrap().length(), 2)
}
