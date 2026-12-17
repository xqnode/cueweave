import assert from 'node:assert/strict'

const compact = text => text.replace(/\s/gu, '')
export function sourceWords(data) {
  return data.words?.map(w => w.text) ?? data.segments.flatMap(s => s.words.map(w => w.word))
}

// Score from the output itself. Independent width oracle for this benchmark's
// Chinese, ASCII and combining characters, not a browser font measurement.
function width(text) {
  let total = 0
  for (const c of text) {
    if (/[\u0300-\u036f\u200d\ufe0f]/u.test(c)) continue
    total += /[\u2e80-\ua4cf\uac00-\ud7a3\uf900-\ufaff\uff01-\uff60\u{1f300}-\u{1faff}\u{20000}-\u{3ffff}]/u.test(c) ? 2 : 1
  }
  return total
}

export function score(data, plan) {
  const words = sourceWords(data)
  const text = compact(words.join(''))
  const limit = data.settings?.max_columns ?? 32
  let cursor = 0, end = 0, pos = 0, short = 0, fast = 0, wide = 0
  const breaks = new Set()
  for (const cue of plan.cues) {
    assert.equal(cue.first, cursor)
    assert.ok(cue.limit > cursor && cue.limit <= words.length)
    assert.ok(cue.start_ms >= end && cue.start_ms < cue.end_ms)
    const duration = cue.end_ms - cue.start_ms
    end = cue.end_ms
    assert.ok(cue.lines.length && cue.lines.length <= 2)
    assert.ok(compact(cue.lines.join('')) === compact(words.slice(cursor, cue.limit).join('')), 'Text mismatch')
    const widths = cue.lines.map(width)
    if (duration < 900) short++
    if (widths.some(n => n > limit)) wide++
    if (widths.reduce((a,b) => a + b, 0) * 1000 > duration * 20) fast++
    for (const line of cue.lines) {
      pos += compact(line).length
      breaks.add(pos)
    }
    cursor = cue.limit
  }
  assert.equal(cursor, words.length)
  let split = 0, matches = 0
  for (const term of new Set((data.terms ?? []).map(compact).filter(Boolean))) {
    for (let i = text.indexOf(term); i !== -1; i = text.indexOf(term, i + term.length)) {
      matches++
      for (let c = 1; c < term.length; c++) if (breaks.has(i + c)) { split++; break }
    }
  }
  return { cues: plan.cues.length, short, fast, wide, split, matches }
}
