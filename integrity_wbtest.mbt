///|
test "Whisper rejects omissions at either level but allows spacing differences" {
  let incomplete =
    #|{"segments":[{"text":"安装依赖","words":[{"word":"安装","start":0,"end":1}]}]}
  let missing =
    #|{"text":"安装依赖","segments":[{"words":[{"word":"安装","start":0,"end":1}]}]}
  let complete =
    #|{"text":"安装 依赖","segments":[{"text":" 安装依赖","words":[{"word":"安装","start":0,"end":1},{"word":" 依赖","start":1,"end":2}]}]}
  assert_true(render(incomplete).contains("segments[0].text"))
  assert_true(render(missing).contains("transcript text"))
  assert_true(@json.parse(render(complete)) is { "plan": _, .. })
}

///|
test "submillisecond overlap across segments cannot be hidden by rounding" {
  let overlap =
    #|{"segments":[{"words":[{"word":"甲","start":0,"end":1.0004}]},{"words":[{"word":"乙","start":1.0001,"end":2}]}]}
  assert_true(render(overlap).contains("overlap"))
}

///|
test "protect terms next to punctuation and preserve meaningful symbols" {
  for
    pair in [
      ("FastAPI", [" Fast", "API。"]),
      (".NET", ["（.N", "ET）"]),
      ("C++", ["C", "+", "+!"]),
      ("call()", ["call", "()。"]),
      ("arr[]", ["（arr", "[]）"]),
    ] {
    let (term, parts) = pair
    let cues = segment(
      timed(parts),
      settings={ ..defaults(), max_columns: 2, },
      terms=[term],
    ).unwrap()
    assert_eq(cues.length(), 1)
    assert_true(cues[0].lines == [parts.join("").trim().to_owned()])
  }
}

///|
test "a term with meaningful punctuation must still match literally" {
  let cues = segment(
    timed(["ca", "ll。"]),
    settings={ ..defaults(), max_columns: 2, },
    terms=["call()"],
  ).unwrap()
  assert_eq(cues.length(), 2)
}

///|
test "repair rejects reversed seconds across segments even when starts round equal" {
  let reversed =
    #|{"repair_ms":20,"segments":[{"words":[{"word":"a","start":1.0004,"end":1.010}]},{"words":[{"word":"b","start":1.0003,"end":2}]}]}
  let tied =
    #|{"repair_ms":20,"segments":[{"words":[{"word":"a","start":1.0004,"end":1.010}]},{"words":[{"word":"b","start":1.0004,"end":2}]}]}
  assert_true(render(reversed).contains("reversed"))
  assert_true(@json.parse(render(tied)) is { "plan": _, .. })
}
