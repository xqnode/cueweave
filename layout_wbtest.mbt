///|
fn timed(texts : Array[String]) -> Array[Word] {
  Array::makei(texts.length(), i => {
    text: texts[i],
    start_ms: i * 350,
    end_ms: (i + 1) * 350,
  })
}

///|
test "Latin spacing, Chinese widths, non-BMP letters and accents" {
  assert_eq(columns("API接口😀"), 9)
  assert_eq(columns("e\u0301"), 1)
  assert_true(
    wrap_text(timed(["Use", " Python", " 写", "脚本"]), 10) ==
    Some(["Use Python", "写脚本"]),
  )
  assert_true(wrap_text(timed(["试", "一", "试"]), 2) is None)
  assert_true(wrap_text(timed(["FastAPI"]), 4) == Some(["FastAPI"]))
}

///|
test "line break keeps punctuation with preceding text" {
  assert_true(
    wrap_text(timed(["甲", "乙", "，", "丙"]), 6) ==
    Some(["甲乙，", "丙"]),
  )
  assert_true(wrap_text(timed(["😀", "好"]), 4) == Some(["😀好"]))
}
