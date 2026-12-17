///|
#derive(FromJson)
priv struct InputWord {
  text : String
  start_ms : Int32
  end_ms : Int32
  speaker : String?
}

///|
#derive(FromJson)
priv struct Request {
  repair_ms : Int32?
  text : String?
  words : Array[InputWord]?
  segments : Array[WhisperSegment]?
  settings : Settings?
  terms : Array[String]?
  strategy : String?
  break_before : Array[Int32]?
  hold_ms : Int32?
  media_end_ms : Int32?
}

///|
fn failure(message : String) -> String {
  let obj : Json = { "error": @json.to_json(message) }
  obj.stringify()
}

///|
/// Single JSON boundary for JavaScript hosts. Performs no filesystem I/O.
#export_name("render")
pub fn render(source : String) -> String {
  let input = @json.parse(source, reject_duplicate_keys=true) catch {
    e => return failure("Invalid JSON: \{e}")
  }
  let req : Request = @json.from_json(input) catch {
    e => return failure("Invalid request: \{e}")
  }
  let speakers = []
  let tolerance = req.repair_ms.unwrap_or(0)
  let original = match (req.words, req.segments) {
    (Some(w), None) =>
      w.map(t => {
        speakers.push(t.speaker)
        let word : Word = {
          text: t.text,
          start_ms: t.start_ms,
          end_ms: t.end_ms,
        }
        word
      })
    (None, Some(segments)) =>
      match transcribed_words(segments, speakers, tolerance > 0) {
        Ok(w) => w
        Err(e) => return failure(e)
      }
    _ => return failure("Provide exactly one of words or segments")
  }
  let (words, changes) = if tolerance == 0 {
    (original, [])
  } else {
    match repair(original, tolerance) {
      Ok(result) => result
      Err(e) => return failure(e)
    }
  }
  let cuts = req.break_before.unwrap_or([])
  if cuts.is_empty() {
    for i in 1..<speakers.length() {
      if speakers[i] != speakers[i - 1] {
        cuts.push(i)
      }
    }
  } else if speakers.any(s => s is Some(_)) {
    return failure("use either speaker labels or break_before")
  }
  if words.is_empty() {
    return failure("words must not be empty")
  }
  if req.text is Some(expected) && !matches_text(expected, words, 0) {
    return failure("transcript text does not match timed words")
  }
  match
    compose(
      words,
      settings=req.settings.unwrap_or(defaults()),
      terms=req.terms.unwrap_or([]),
      strategy=req.strategy.unwrap_or("optimal"),
      break_before=cuts,
      hold_ms=req.hold_ms.unwrap_or(350),
      media_end_ms=req.media_end_ms,
    ) {
    Err(e) => failure(e)
    Ok(plan) => {
      let response : Json = {
        "plan": @json.to_json(plan),
        "corrections": @json.to_json(changes),
        "srt": @json.to_json(plan.srt()),
        "vtt": @json.to_json(plan.vtt()),
      }
      response.stringify()
    }
  }
}
