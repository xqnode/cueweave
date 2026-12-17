import {score} from '../bench/metrics.mjs'
import test from 'node:test'
import assert from 'node:assert/strict'

test('score recomputes findings and rejects dropped words independently', () => {
  const data = { words:[{text:' Fast'},{text:'API'}], terms:['FastAPI'], settings:{max_columns:3} }
  const cue = { first:0,limit:2,lines:['Fast','API'],start_ms:0,end_ms:200 }
  assert.deepEqual(score(data,{cues:[cue],review:[]}),
    {cues:1,wide:1,short:1,fast:1,split:1,matches:1})
  assert.throws(() => score(data,{cues:[{...cue,lines:['Fast']}]}))
  assert.throws(() => score(data,{cues:[cue,cue]}))
})
