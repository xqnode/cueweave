///|
fn unwrapped(text : String) -> String {
  text
  .trim_start(chars="（《【“‘([")
  .to_owned()
  .trim_end(chars="。！？、，；：）》】”’.,;:!?)]")
  .to_owned()
}

///|
/// Prefer the longest match, including tokens with attached punctuation.
/// Never join across a pause. Keep original spelling and word offsets.
fn group_terms(
  words : Array[Word],
  runs : Array[Span],
  terms : Array[String],
) -> (Array[Word], Array[Int32]) {
  let known : Map[String, Bool] = Map([])
  // A closing bracket may belong to the term itself, as in call() or arr[].
  // Look up the core, but require the complete spelling in the source.
  let decorated : Map[String, Array[String]] = Map([])
  let mut longest = 0
  for term in terms {
    let key = term.trim().to_owned()
    if !key.is_empty() && !known.contains(key) {
      known[key] = true
      let core = unwrapped(key)
      if core != key && !core.is_empty() {
        if decorated.get(core) is Some(variants) {
          variants.push(key)
        } else {
          decorated[core] = [key]
        }
      }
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
      let prefix = s.length() - s.trim_start(chars="（《【“‘([").length()
      for j in (i + 1)..<run.limit {
        if s.length() - prefix >= longest {
          break
        }
        s = s + words[j].text
        let raw = s.trim_end().to_owned()
        let bare = unwrapped(raw)
        if known.contains(raw) ||
          known.contains(bare) ||
          (
            decorated.get(bare) is Some(variants) &&
            variants.any(key => raw.contains(key))
          ) {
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
