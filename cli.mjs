import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { resolve, dirname, join } from 'node:path'

async function main(args) {
  if (args.length === 1 && args[0] === '--help') {
    console.log('node cli.mjs INPUT.json NEW_DIRECTORY\nAccepts Whisper word timestamps or integer milliseconds. Existing directories are protected.')
    return
  }
  if (args.length !== 2) throw Error('Usage: node cli.mjs INPUT.json NEW_DIRECTORY')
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
  }
  for (const [name, text] of Object.entries(files)) {
    await writeFile(join(dir, name), text, { flag: 'wx' })
  }
  console.log(plan.cues.length + ' cues, ' + plan.review.length + ' findings in ' + dir)
}

main(process.argv.slice(2)).catch(error => {
  console.error('CueWeave: ' + error.message)
  process.exitCode = 1
})
