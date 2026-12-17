///|
fn two_digits(value : Int32) -> String {
  if value < 10 {
    "0\{value}"
  } else {
    value.to_string()
  }
}

///|
fn clock(ms : Int32, separator : String) -> String {
  let h = two_digits(ms / 3600000)
  let m = two_digits(ms / 60000 % 60)
  let s = two_digits(ms / 1000 % 60)
  let frac = ms % 1000
  "\{h}:\{m}:\{s}\{separator}\{frac/100}\{two_digits(frac%100)}"
}

///|
fn escape_caption(text : String) -> String {
  let out = StringBuilder()
  for c in text {
    match c {
      '&' => out.write_string("&amp;")
      '<' => out.write_string("&lt;")
      '>' => out.write_string("&gt;")
      _ => out.write_char(c)
    }
  }
  out.to_string()
}

///|
fn subtitles(cues : Array[Cue], web : Bool) -> String {
  let buf = StringBuilder()
  let sep = if web { "." } else { "," }
  if web {
    buf.write_string("WEBVTT\n\n")
  }
  for i, cue in cues {
    if !web {
      buf.write_string("\{i+1}\n")
    }
    buf.write_string(clock(cue.start_ms, sep))
    buf.write_string(" --> ")
    buf.write_string(clock(cue.end_ms, sep))
    buf.write_string("\n")
    for text in cue.lines {
      buf.write_string(escape_caption(text))
      buf.write_string("\n")
    }
    buf.write_string("\n")
  }
  buf.to_string()
}

///|
/// Render as UTF-8 ready SRT using LF and numbered cues.
pub fn Plan::srt(self : Plan) -> String {
  subtitles(self.cues, false)
}

///|
/// Render as a stand-alone WebVTT track with plain text payloads.
pub fn Plan::vtt(self : Plan) -> String {
  subtitles(self.cues, true)
}
