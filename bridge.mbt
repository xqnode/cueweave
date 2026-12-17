///|
#derive(FromJson)
priv struct Request {
  text : String?
  words : Array[Word]?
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
  let words = match (req.words, req.segments) {
    (Some(w), None) => w
    (None, Some(segments)) =>
      match transcribed_words(segments) {
        Ok(w) => w
        Err(e) => return failure(e)
      }
    _ => return failure("Provide exactly one of words or segments")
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
      break_before=req.break_before.unwrap_or([]),
      hold_ms=req.hold_ms.unwrap_or(350),
      media_end_ms=req.media_end_ms,
    ) {
    Err(e) => failure(e)
    Ok(plan) => {
      let response : Json = {
        "plan": @json.to_json(plan),
        "srt": @json.to_json(plan.srt()),
        "vtt": @json.to_json(plan.vtt()),
      }
      response.stringify()
    }
  }
}
