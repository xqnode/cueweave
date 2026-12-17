///|
test "reject ambiguous timing sources before writing any output" {
  let bad = [
    (
      #|{"blocks":[],"words":[]}
    ),
    (
      #|{"blocks":[],"hold_ms":40}
    ),
    (
      #|{"blocks":[],"repair_ms":20}
    ),
    (
      #|{"blocks":[],"media_end_ms":900}
    ),
    (
      #|{"blocks":[],"strategy":"fixed"}
    ),
    (
      #|{"break_before":[1],"words":[{"text":"a","speaker":"A","start_ms":0,"end_ms":10},{"text":"b","start_ms":10,"end_ms":20}]}
    ),
    (
      #|{"repair_ms":3,"words":[{"text":"a","start_ms":0,"end_ms":100},{"text":"b","start_ms":80,"end_ms":200}]}
    ),
    (
      #|{"segments":[{"words":[{"word":"a","start":1,"end":0.4}]}]}
    ),
    (
      #|{"words":[{"text":"a","start_ms":0,"end_ms":100}],"hold_ms":-1}
    ),
  ]
  for s in bad {
    assert_true(@json.parse(render(s)) is { "error": String(_), .. })
  }
  assert_true(check_input("{\"a\":0,\"a\":1}").contains("Invalid JSON"))
  assert_eq(check_input("{}"), "")
}

///|
test "locked block JSON preserves a long cue and the warning together" {
  let source =
    #|{"blocks":[{"parts":["好","消息"],"start_ms":10,"end_ms":7510}]}
  assert_true(
    @json.parse(render(source))
    is {
      "plan": {
        "review": [{ "code": "long_ms", "observed": 7500, .. }],
        "cues": [{ "end_ms": 7510, "lines": ["好消息"], .. }],
        ..
      },
      ..
    },
  )
  let empty : Block = { parts: [], start_ms: 0, end_ms: 90, }
  assert_true(reflow([empty]) is Err(_))
  assert_true(reflow([{ ..empty, parts: [" "], }]) is Err(_))
  assert_true(reflow([{ ..empty, parts: ["hi"], }], terms=[""]) is Err(_))
}

///|
test "configuration validation and tagged input exercise the public adapters" {
  let w = timed(["甲", "乙"])
  assert_true(compose(w, settings={ ..defaults(), max_ms: 0, }) is Err(_))
  assert_true(compose(w, settings={ ..defaults(), pause_ms: 0, }) is Err(_))
  assert_true(wrap_text([], 0) is None)
  let marked =
    #|{"words":[{"text":"a","start_ms":0,"end_ms":100},{"text":"b","start_ms":100,"end_ms":200}],"break_before":[1]}
  assert_true(render(marked).contains("speaker"))
}
