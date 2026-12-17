import { test } from 'node:test'
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { parseSrt } from '../studio/input.mjs'
import { render } from '../_build/js/release/build/cueweave.js'

test('a missing SRT spacer must never hide the next timing line', () => {
  const s = '1\n00:00:00,000 --> 00:00:01,000\nabc\n2\n00:00:01,000\t-->\t00:00:02,000\nxyz'
  assert.throws(()=>parseSrt(s),/block/)
  assert.equal(parseSrt('00:00:00,000 --> 00:00:01,000\nA --> B')[0].parts.join(''),'A --> B')
})

test('repair mode cannot conceal a raw overlap erased by rounding', () => {
  const segments = [{words:[{word:'a',start:0,end:1.0004},{word:'b',start:1.0003,end:2}]}]
  assert.match(JSON.parse(render(JSON.stringify({segments,repair_ms:20}))).error,/overlap/)
})

test('benchmark rejects ambiguous private input without echoing fragments', t => {
  const dir = mkdtempSync(join(tmpdir(),'cueweave-bench-'))
  t.after(()=>rmSync(dir,{recursive:true,force:true}))
  const f = join(dir,'test.json')
  const word = '[{"text":"private-sample","start_ms":0,"end_ms":1000}]'
  for (const s of ['{"words":'+word+',"words":'+word+'}','{"words":'+word+' broken']) {
    writeFileSync(f,s)
    const result = spawnSync(process.execPath,['bench/run.mjs',f],{encoding:'utf8'})
    assert.equal(result.status,1)
    assert.doesNotMatch(result.stderr + result.stdout,/private-sample/)
  }
})

test('benchmark fixes holds at 350 ms for every submitted sample', t => {
  const dir = mkdtempSync(join(tmpdir(),'cueweave-bench-'))
  t.after(()=>rmSync(dir,{recursive:true,force:true}))
  const f = join(dir,'test.json')
  const words = [{text:'A',start_ms:0,end_ms:600},{text:'B',start_ms:1500,end_ms:2400}]
  for (const hold_ms of [0,350]) {
    writeFileSync(f,JSON.stringify({words,hold_ms}))
    const result = spawnSync(process.execPath,['bench/run.mjs',f],{encoding:'utf8'})
    assert.equal(result.status,0,result.stderr)
    for (const method of Object.values(JSON.parse(result.stdout).results)) assert.equal(method.short,0)
  }
})
