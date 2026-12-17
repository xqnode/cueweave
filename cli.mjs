import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { resolve, dirname, join } from 'node:path'

const labels = {
  short_ms: ['时间过短', '毫秒，建议至少'],
  long_ms: ['时间过长', '毫秒，建议至多'],
  wide_line: ['单行太宽', '列，建议至多'],
  fast_columns_per_second: ['阅读过快', '列/秒，建议至多'],
}

function time(ms) {
  const hours = String(Math.floor(ms / 3600000)).padStart(2, '0')
  return hours + new Date(ms).toISOString().slice(13, 23)
}

function checklist({ cues, review }) {
  const lines = [`共 ${cues.length} 条字幕，${review.length} 项需复查`]
  let current = 0
  for (const { cue, code, observed, target } of review) {
    if (cue !== current) {
      current = cue
      const c = cues[cue - 1]
      lines.push('', `#${cue}  ${time(c.start_ms)} → ${time(c.end_ms)}`, ...c.lines)
    }
    const [label, unit] = labels[code]
    lines.push(`  · ${label}，实际 ${observed} ${unit} ${target}`)
  }
  return lines.join('\n') + '\n'
}

async function main(args) {
  if (args.length === 1 && args[0] === '--help') {
    console.log('node cli.mjs INPUT.json NEW_DIRECTORY [--strict]\nAccepts Whisper word timestamps or integer milliseconds. Existing directories are protected.\n--strict exits with status 2 after exporting if any cue needs review.')
    return
  }
  const strict = args.length === 3 && args[2] === '--strict'
  if (!strict && args.length !== 2) throw Error('Usage: node cli.mjs INPUT.json NEW_DIRECTORY [--strict]')
  const [input, dest] = args
  const { render } = await import('./_build/js/release/build/cueweave.js').catch(error => {
    if (error.code === 'ERR_MODULE_NOT_FOUND') throw Error('Build first with moon build --target js --release')
    throw error
  })
  const raw = await readFile(input)
  const source = new TextDecoder('utf-8', { fatal: true }).decode(raw)
  const { error, plan, srt, vtt } = JSON.parse(render(source))
  if (error) throw Error(error)
  const dir = resolve(dest)
  await mkdir(dirname(dir), { recursive: true })
  await mkdir(dir).catch(error => {
    if (error.code === 'EEXIST') throw Error('Choose a new output directory. Already exists: ' + dir)
    throw error
  })
  const files = {
    'captions.srt': srt,
    'captions.vtt': vtt,
    'plan.json': JSON.stringify(plan, null, 2) + '\n',
    'review.txt': checklist(plan),
  }
  for (const [name, text] of Object.entries(files)) {
    await writeFile(join(dir, name), text, { flag: 'wx' })
  }
  console.log(plan.cues.length + ' cues, ' + plan.review.length + ' findings in ' + dir)
  if (strict && plan.review.length) process.exitCode = 2
}

main(process.argv.slice(2)).catch(error => {
  console.error('CueWeave: ' + error.message)
  process.exitCode = 1
})
