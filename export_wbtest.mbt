///|
test "hour rollover, millisecond padding and literal code examples" {
  let p = compose([
    { text: "Map<K,V> && x", start_ms: 3599002, end_ms: 3600075, },
  ]).unwrap()
  assert_eq(
    p.srt(),
    "1\n00:59:59,002 --> 01:00:00,075\nMap&lt;K,V&gt; &amp;&amp; x\n\n",
  )
  assert_eq(
    p.vtt(),
    "WEBVTT\n\n00:59:59.002 --> 01:00:00.075\nMap&lt;K,V&gt; &amp;&amp; x\n\n",
  )
}

///|
test "sequential counters and empty tracks" {
  let p = compose(timed(["甲", "乙"]), settings={ ..defaults(), max_ms: 350, }).unwrap()
  assert_eq(
    p.srt(),
    "1\n00:00:00,000 --> 00:00:00,350\n甲\n\n2\n00:00:00,350 --> 00:00:00,700\n乙\n\n",
  )
  assert_eq(compose([]).unwrap().vtt(), "WEBVTT\n\n")
}
