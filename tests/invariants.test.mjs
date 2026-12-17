import test from 'node:test'
import assert from 'node:assert/strict'
import { render } from '../_build/js/release/build/cueweave.js'

const run = data => {
  const result = JSON.parse(render(JSON.stringify(data)))
  assert.equal(result.error, undefined)
  return result
}

test('seeded mixed-script transcripts conserve text, order and hard pauses', () => {
  let state = 12427
  function pick(n) {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0
    return Math.floor((state / 2 ** 32) * n)
  }
  const pieces = ['你', ' A', 'Fast', 'API', '。', '😀', '，', 'e\u0301', ' x<3', '中', '🙂', 'API<T>', 'B', '！']
  for (let trial = 0; trial < 300; trial++) {
    let end = 0
    const words = Array.from({ length: 1 + pick(90) }, () => {
      const start_ms = end + (pick(8) === 0 ? 650 : pick(260))
      end = start_ms + 1 + pick(1500)
      return { text: pieces[pick(pieces.length)], start_ms, end_ms: end }
    })
    const settings = { max_ms: 500 + pick(5500), max_columns: 2 + pick(40), pause_ms: 650 }
    const { plan, srt, vtt } = run({ words, settings, terms: ['FastAPI', '中 A'] })
    const normalize = text => text.replaceAll(' ', '')
    let cursor = 0
    let previousEnd = 0
    for (const cue of plan.cues) {
      const { first, limit, start_ms, end_ms, lines } = cue
      assert.equal(first, cursor)
      assert.ok(limit > first && limit <= words.length)
      assert.ok(previousEnd <= start_ms && start_ms === words[first].start_ms)
      assert.ok(end_ms >= words[limit - 1].end_ms && end_ms <= end)
      assert.ok(lines.length >= 1 && lines.length <= 2 && lines.every(line => line.trim()))
      assert.equal(normalize(lines.join('')), normalize(words.slice(first, limit).map(w => w.text).join('')))
      for (let i = first + 1; i < limit; i++) {
        assert.ok(words[i].start_ms - words[i - 1].end_ms < 650)
      }
      cursor = limit
      previousEnd = end_ms
    }
    assert.equal(cursor, words.length)
    assert.equal(srt.trim().split('\n\n').length, plan.cues.length)
    assert.equal(vtt.trim().split('\n\n').length, plan.cues.length + 1)
  }
})

// Independent exhaustive oracle on short ASCII runs. No punctuation,
// no pauses, and a wide line isolate duration and boundary decisions.
test('planner matches exhaustive cut enumeration on small timelines', () => {
  for (let n = 1; n <= 10; n++) {
    for (const max_ms of [650, 900, 1450, 2350, 4300]) {
      let end = 0
      const words = Array.from({ length: n }, (_, i) => {
        const start_ms = end
        end += 100 + (173 * (i + n)) % 540
        return { text: 'x', start_ms, end_ms: end }
      })
      const score = cuts => {
        let i = 0
        let cost = 0
        for (const j of cuts) {
          const ms = words[j - 1].end_ms - words[i].start_ms
          if (ms > max_ms) return Infinity
          cost += 36 + Math.floor(Math.max(0, 900 - ms) / 5) + (j === n ? 0 : 65)
          i = j
        }
        return cost
      }
      let optimum = Infinity
      for (let mask = 0; mask < 2 ** (n - 1); mask++) {
        const cuts = []
        for (let j = 1; j < n; j++) if (mask & (1 << (j - 1))) cuts.push(j)
        optimum = Math.min(optimum, score([...cuts, n]))
      }
      const { plan } = run({ words, settings: { max_columns: 32, max_ms, pause_ms: 650 } })
      assert.equal(score(plan.cues.map(c => c.limit)), optimum)
    }
  }
})
