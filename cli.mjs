import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { resolve, dirname, join } from 'node:path'
import { readSource, profiles } from './studio/input.mjs'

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
    console.log('node cli.mjs INPUT.json|INPUT.srt NEW_DIRECTORY [--strict] [--repair] [--portrait|--landscape]\n--repair allows at most 20 ms per endpoint on JSON only.\n--strict exits with status 2 after exporting if any cue needs review or changed timing.')
    return
  }
  const [input, dest, ...flags] = args
  const strict = flags.includes('--strict')
  const variants = flags.filter(f => ['--portrait','--landscape'].includes(f))
  if (!input || !dest || dest.startsWith('--') || variants.length > 1 ||
      flags.some(f => !['--repair','--strict', ...variants].includes(f))) throw Error('Usage: node cli.mjs --help')
  const { render, checkInput } = await import('./_build/js/release/build/cueweave.js').catch(error => {
    if (error.code === 'ERR_MODULE_NOT_FOUND') throw Error('Build first with moon build --target js --release')
    throw error
  })
  const raw = await readFile(input)
  const source = new TextDecoder('utf-8', { fatal: true }).decode(raw)
  const data = readSource(source, input, checkInput)
  if (variants.length) data.settings = { max_ms: 5000, pause_ms: 650, ...data.settings, max_columns: profiles[variants[0].slice(2)] }
  if (flags.includes('--repair')) data.repair_ms = 20
  const { error, plan, srt, vtt, corrections } = JSON.parse(render(JSON.stringify(data)))
  if (error) throw Error(error)
  plan.corrections = corrections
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
    'review.txt': checklist(plan) + (corrections.length ? '时间调整 ' + corrections.length + ' 处，详见 plan.json\n' : ''),
  }
  for (const [name, text] of Object.entries(files)) {
    await writeFile(join(dir, name), text, { flag: 'wx' })
  }
  console.log(plan.cues.length + ' cues, ' + plan.review.length + ' findings in ' + dir)
  if (corrections.length) console.log(corrections.length + ' words retimed. See plan.json')
  if (strict && (plan.review.length || corrections.length)) process.exitCode = 2
}

main(process.argv.slice(2)).catch(error => {
  console.error('CueWeave: ' + error.message)
  process.exitCode = 1
})
