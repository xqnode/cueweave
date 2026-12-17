// Keep Latin identifiers intact, attach spaces to the following piece and
// split other text only on extended grapheme boundaries.
const graphemes = new Intl.Segmenter('und', { granularity: 'grapheme' })
function pieces(text) {
  const parts = []
  let space = ''
  let latin = false
  for (const { segment } of graphemes.segment(text.trim())) {
    if (/^\s+$/u.test(segment)) {
      space += segment
      continue
    }
    const letter = /^[\p{Script=Latin}\p{N}_]/u.test(segment)
    if (letter && latin && !space) parts[parts.length - 1] += segment
    else parts.push(space + segment)
    latin = letter
    space = ''
  }
  return parts
}

function time(value) {
  const match = /^(\d{2}):([0-5]\d):([0-5]\d)[,.](\d{3})$/.exec(value)
  if (!match) throw Error('Invalid SRT timestamp: ' + value)
  const [, h, m, s, ms] = match.map(Number)
  return ((h * 60 + m) * 60 + s) * 1000 + ms
}

const timing = /^(\d{2}:\d{2}:\d{2}[,.]\d{3})\s+-->\s+(\d{2}:\d{2}:\d{2}[,.]\d{3})$/
export function parseSrt(source) {
  if (!source.trim()) throw Error('Empty SRT')
  return source.trim().replace(/\r\n?/g, '\n').split(/\n[ \t]*\n+/).map((chunk, i) => {
    const lines = chunk.split('\n')
    if (/^\d+$/.test(lines[0].trim())) lines.shift()
    const pair = timing.exec(lines.shift()?.trim())
    if (!pair || !lines.length || lines.some(l => timing.test(l.trim()))) {
      throw Error('Invalid SRT block #' + (i + 1))
    }
    const text = lines.map(l => l.trim()).join('\n')
      .replace(/(?<=\p{Script=Han})\n(?=\p{Script=Han})/gu, '')
      .replaceAll('\n', ' ').replaceAll('&gt;', '>').replaceAll('&lt;', '<').replaceAll('&amp;', '&')
    return { start_ms: time(pair[1]), end_ms: time(pair[2]), parts: pieces(text) }
  })
}

export function readSource(source, name, checkInput) {
  if (/\.srt$/i.test(name)) return { blocks: parseSrt(source) }
  const problem = checkInput(source)
  if (problem) throw Error(problem)
  const data = JSON.parse(source)
  if (!data || Array.isArray(data) || typeof data !== 'object') throw Error('Expected a JSON object')
  return data
}

export const profiles = { landscape: 32, portrait: 18 }
