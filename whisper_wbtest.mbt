///|
test "Whisper seconds, leading spaces and cross-segment term are retained" {
  let body =
    #|{"segments":[{"words":[{"word":" Moon","start":0.0256,"end":0.61}]},{"words":[{"word":" Bit","start":0.61,"end":1.29}]}],"terms":["Moon Bit"],"settings":{"max_columns":4,"pause_ms":650,"max_ms":4000}}
  let response = @json.parse(render(body))
  assert_true(
    response
    is {
      "plan": {
        "cues": [
          {
            "lines": ["Moon Bit"],
            "start_ms": 26,
            "end_ms": 1290,
            "limit": 2,
            ..
          },
        ],
        ..
      },
      ..
    },
  )
}

///|
test "never drop a segment without timed words or guess zero durations" {
  for
    body in [
      "{\"segments\":[{\"text\":\"Hi\"}]}", "{\"segments\":[{\"words\":[]}]}", "{\"words\":[],\"segments\":[]}",
      "{\"segments\":[{\"words\":[{\"word\":\"hi\",\"start\":0,\"end\":0.0002}]}]}",
    ] {
    assert_true(@json.parse(render(body)) is { "error": String(_), .. })
  }
}
