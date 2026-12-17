///|
test "optional repairs preserve source indexes and media bounds including a zero tail" {
  let w = timed(["a", "b", "c", "d"])
  for i in 1..<4 {
    w[i] = { ..w[i], start_ms: 350, end_ms: 350, }
  }
  let (fixed, changes) = repair(w, 3).unwrap()
  assert_eq(changes.length(), 4)
  assert_eq(fixed[0].end_ms, 347)
  assert_eq(fixed[3].end_ms, 350)
  assert_eq(w[0].end_ms, 350)
  assert_true(fixed.map(t => t.text) == w.map(t => t.text))
  assert_true(repair(w, 2) is Err(_))
  assert_true(repair(w, 101) is Err(_))
  assert_true(repair([{ text: "x", start_ms: 0, end_ms: 0, }], 5) is Err(_))
  assert_true(repair([{ text: "x", start_ms: 2, end_ms: 1, }], 5) is Err(_))
}

///|
test "repair is opt in and independent of Whisper speaker boundaries" {
  let s =
    #|{"repair_ms":10,"segments":[{"speaker":"a","words":[{"word":"Hi","start":0,"end":1.01}]},{"speaker":"b","words":[{"word":"Bye","start":1,"end":2}]}]}
  assert_true(
    @json.parse(render(s))
    is {
      "corrections": [{ "index": 0, .. }],
      "plan": {
        "cues": [
          { "reason": "speaker", "end_ms": 1000, .. },
          { "start_ms": 1000, .. },
        ],
        ..
      },
      ..
    },
  )
  let t =
    #|{"words":[{"text":"A","start_ms":0,"end_ms":310,"speaker":"1"},{"text":"B","start_ms":310,"end_ms":700,"speaker":"2"}]}
  assert_true(
    @json.parse(render(t))
    is { "plan": { "cues": [{ "reason": "speaker", .. }, _], .. }, .. },
  )
}
