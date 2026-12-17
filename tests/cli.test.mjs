import test from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync, readFileSync, existsSync, writeFileSync, rmSync } from 'node:fs'
import { spawnSync } from 'node:child_process'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

function fixture(t, filename = 'input.json') {
  const dir = mkdtempSync(join(tmpdir(), 'cueweave-'))
  t.after(() => rmSync(dir, { recursive: true, force: true }))
  const dest = join(dir, '字幕')
  const input = join(dir, filename)
  const run = (...args) => spawnSync(process.execPath, [
    fileURLToPath(new URL('../cli.mjs', import.meta.url)), input, dest, ...args,
  ], { cwd: dir, encoding: 'utf8' })
  const read = name => readFileSync(join(dest, name), 'utf8')
  return { dest, input, run, read }
}

test('Whisper example writes both tracks and explains the strict status', t => {
  const { input, run, read, dest } = fixture(t)
  writeFileSync(input, readFileSync(new URL('../examples/lesson.json', import.meta.url)))
  const result = run('--strict')
  assert.equal(result.status, 2, result.stderr)
  assert.equal(JSON.parse(read('plan.json')).cues.length, 3)
  assert.match(read('captions.srt'), /我们先用 FastAPI\n写一个接口。/)
  assert.match(read('captions.vtt'), /^WEBVTT\n\n00:00:00.080 --> 00:00:02.520/)
  assert.match(read('review.txt'), /#3  00:00:06.800 → 00:00:07.620\n注意返回值。\n.*820.*900/)
  writeFileSync(join(dest, 'captions.srt'), 'manual edits')
  assert.equal(run().status, 1)
  assert.equal(read('captions.srt'), 'manual edits')
})

test('rejects broken transcripts before creating a directory', t => {
  const { input, run, dest } = fixture(t)
  for (const source of [Buffer.from([255]), 'bad json', '{"segments":[{"text":"no timestamps"}]}',
    '{"words":[],"words":[{"text":"hello","start_ms":0,"end_ms":990}]}']) {
    writeFileSync(input, source)
    assert.equal(run().status, 1)
    assert.ok(!existsSync(dest))
  }
})

test('clean UTF-8 BOM input passes strict mode', t => {
  const { input, run, read } = fixture(t)
  writeFileSync(input, '\uFEFF{"words":[{"text":"你好","start_ms":0,"end_ms":950}]}')
  const result = run('--strict')
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(JSON.parse(read('plan.json')).review, [])
})

test('hours beyond 24 do not wrap in the checklist', t => {
  const { input, run, read } = fixture(t)
  writeFileSync(input, '{"words":[{"text":"hello","start_ms":90000000,"end_ms":90000040}]}')
  assert.equal(run().status, 0)
  assert.match(read('review.txt'), /25:00:00.000 → 25:00:00.040/)
})

test('portrait SRT stays on the source clock and rejects ambiguous edits', t => {
  const { input, run, read, dest } = fixture(t, 'input.srt')
  const raw = readFileSync(new URL('../examples/locked.srt', import.meta.url), 'utf8')
  for (const bad of [raw.replace('03,050', '02,000'), raw.replace('00,200', '60,000'), raw.replace(/\n\n/, '\n')]) {
    writeFileSync(input, bad)
    assert.equal(run().status, 1)
    assert.equal(existsSync(dest), false)
  }
  writeFileSync(input, raw.replaceAll('\n', '\r\n'))
  assert.equal(run('--portrait').status, 0)
  assert.match(read('captions.srt'), /03,050 --> 00:00:05,700\n用 Spring AI\n调用这个接口。/)
})

test('timing repair requires opt-in and produces before/after evidence', t => {
  const { input, run, read } = fixture(t)
  writeFileSync(input, JSON.stringify({words:[
    {text:'甲',start_ms:0,end_ms:1010},{text:'乙',start_ms:1000,end_ms:2000},
  ]}))
  assert.equal(run().status, 1)
  assert.equal(run('--repair','--strict').status, 2)
  const { corrections: [change] } = JSON.parse(read('plan.json'))
  assert.deepEqual([change.index,change.before.end_ms,change.after.end_ms],[0,1010,1000])
})

test('presets never hide malformed settings or repair tolerances', t => {
  const {input, dest, run, read} = fixture(t)
  const words = [{text:'1234567890',start_ms:0,end_ms:900}]
  const valid = {max_columns:4,max_ms:800,pause_ms:650}
  for (const settings of ['bad', null, false, {max_columns:4}, {...valid,max_columns:1}]) {
    writeFileSync(input,JSON.stringify({words,settings}))
    for (const preset of ['--portrait','--landscape']) {
      assert.equal(run(preset).status,1)
      assert.ok(!existsSync(dest))
    }
  }
  writeFileSync(input,JSON.stringify({words,repair_ms:101}))
  assert.equal(run('--repair').status,1)
  assert.ok(!existsSync(dest))
  writeFileSync(input,JSON.stringify({words,settings:valid}))
  assert.equal(run('--portrait').status,0)
  assert.deepEqual(JSON.parse(read('plan.json')).review.map(r=>r.code),['long_ms'])
})
