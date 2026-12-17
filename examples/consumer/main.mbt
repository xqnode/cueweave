///|
fn main {
  let result = @cueweave.compose(
    [
      { text: "打开", start_ms: 0, end_ms: 410, },
      { text: " Fast", start_ms: 420, end_ms: 800, },
      { text: "API。", start_ms: 800, end_ms: 1200, },
    ],
    terms=["FastAPI"],
  )
  match result {
    Ok(plan) => println(plan.vtt())
    Err(message) => abort(message)
  }
}
