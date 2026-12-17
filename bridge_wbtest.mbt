///|
test "bridge returns both tracks and a source map with default settings" {
  let body =
    #|{"words":[{"text":"你好","start_ms":0,"end_ms":920}]}
  let response = @json.parse(render(body))
  assert_true(
    response
    is {
      "plan": { "cues": [{ "first": 0, "limit": 1, .. }], "review": [], .. },
      "srt": String(_),
      "vtt": String(_),
      ..
    },
  )
}

///|
test "bad JSON, duplicate keys and non-integer timestamps cannot produce tracks" {
  for
    body in [
      "[]", "{", "{\"words\":[],\"words\":[]}", "{\"words\":[]}", "{\"words\":[{\"text\":\"Hi\",\"start_ms\":0,\"end_ms\":1.1}]}",
    ] {
    assert_true(@json.parse(render(body)) is { "error": String(_), .. })
  }
}
