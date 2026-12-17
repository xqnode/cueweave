///|
/// Approximate terminal cells, not font metrics. Never split a token.
pub fn columns(text : String) -> Int32 {
  let mut width = 0
  for c in text {
    let n = c.to_int()
    width += if (n >= 0x300 && n <= 0x36F) || n == 0x200D || n == 0xFE0F {
      0
    } else if (n >= 0x2E80 && n <= 0xA4CF) ||
      (n >= 0xAC00 && n <= 0xD7A3) ||
      (n >= 0xF900 && n <= 0xFAFF) ||
      (n >= 0xFF01 && n <= 0xFF60) ||
      (n >= 0x1F300 && n <= 0x1FAFF) ||
      (n >= 0x20000 && n <= 0x3FFFF) {
      2
    } else {
      1
    }
  }
  width
}

///|
priv struct Metrics {
  offset : Array[Int32]
  leading : Array[Int32]
  trailing : Array[Int32]
  bad_break : Array[Bool]
  full_stop : Array[Bool]
  comma : Array[Bool]
}

///|
fn measure(words : Array[Word]) -> Metrics {
  let offset = [0]
  let leading = []
  let trailing = []
  let bad_break = [false]
  let full_stop = []
  let comma = []
  let mut opened = false
  for i, w in words {
    let text = w.text.trim().to_owned()
    let left = w.text.length() - w.text.trim_start().length()
    let right = w.text.length() - w.text.trim_end().length()
    leading.push(left)
    trailing.push(right)
    offset.push(offset[i] + left + right + columns(text).max(1))
    if i > 0 {
      bad_break.push(
        opened ||
        "，、。；：！？）》】”’.,;:!?)]".contains(text[0:1]),
      )
    }
    let last = text[text.length() - 1:]
    opened = "（《【“‘([".contains(last)
    full_stop.push("。！？.!?".contains(last))
    comma.push("，、；：,;:".contains(last))
  }
  { offset, leading, trailing, bad_break, full_stop, comma, }
}

///|
fn Metrics::width(self : Metrics, i : Int32, j : Int32) -> Int32 {
  self.offset[j] - self.offset[i] - self.leading[i] - self.trailing[j - 1]
}

///|
/// Use one line if it fits. Otherwise prefer balanced lines and keep closing
/// punctuation attached to the preceding token. A single wide token survives.
fn Metrics::wrap(self : Metrics, i : Int32, j : Int32, limit : Int32) -> Int32? {
  if self.width(i, j) <= limit || j == i + 1 {
    return Some(j)
  }
  let mut best = None
  let mut cost = 1000000
  for k in (i + 1)..<j {
    let a = self.width(i, k)
    if a > limit {
      break
    }
    let b = self.width(k, j)
    if b > limit {
      continue
    }
    let penalty = if self.bad_break[k] { 1000 } else { 0 }
    let punctuation = if self.full_stop[k - 1] || self.comma[k - 1] {
      0
    } else {
      2
    }
    let delta = (a - b).abs() + penalty + punctuation
    if delta < cost {
      best = Some(k)
      cost = delta
    }
  }
  best
}

///|
fn line(words : Array[Word], i : Int32, j : Int32) -> String {
  let buf = StringBuilder()
  for k in i..<j {
    buf.write_string(words[k].text)
  }
  buf.to_string().trim().to_owned()
}

///|
/// Lay out one short phrase on at most two lines, without reordering text.
pub fn wrap_text(words : Array[Word], max_columns : Int32) -> Array[String]? {
  if words.is_empty() ||
    max_columns < 1 ||
    words.any(w => w.text.trim().is_empty()) {
    return None
  }
  let m = measure(words)
  let n = words.length()
  match m.wrap(0, n, max_columns) {
    None => None
    Some(k) if k == n => Some([line(words, 0, n)])
    Some(k) => Some([line(words, 0, k), line(words, k, n)])
  }
}
