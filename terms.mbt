///|
/// Longest exact match at token boundaries, ignoring whitespace around
/// the phrase only. Never join across a pause. Keep original word offsets.
fn group_terms(
  words : Array[Word],
  runs : Array[Span],
  terms : Array[String],
) -> (Array[Word], Array[Int32]) {
  let known : Map[String, Bool] = Map([])
  let mut longest = 0
  for term in terms {
    let key = term.trim().to_owned()
    if !key.is_empty() {
      known[key] = true
      longest = longest.max(key.length())
    }
  }
  let packed = []
  let index = [0]
  for run in runs {
    let mut i = run.first
    while i < run.limit {
      let mut end = i + 1
      let mut s = words[i].text.trim_start().to_owned()
      for j in (i + 1)..<run.limit {
        if s.length() >= longest {
          break
        }
        s = s + words[j].text
        if known.contains(s.trim_end().to_owned()) {
          end = j + 1
        }
      }
      let buf = StringBuilder()
      for k in i..<end {
        buf.write_string(words[k].text)
      }
      packed.push({
        text: buf.to_string(),
        start_ms: words[i].start_ms,
        end_ms: words[end - 1].end_ms,
      })
      index.push(end)
      i = end
    }
  }
  (packed, index)
}
