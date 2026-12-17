import { readFileSync } from 'node:fs'
import { performance } from 'node:perf_hooks'
import { render, checkInput } from '../_build/js/release/build/cueweave.js'
import { readSource } from '../studio/input.mjs'
import { score, sourceWords } from './metrics.mjs'

const methods = ['fixed', 'greedy', 'optimal', 'noGlossary']
function benchmark(label, data, n) {
  const results = {}
  for (const method of methods) {
    const request = JSON.stringify({ ...data, strategy: method === 'noGlossary' ? 'optimal' : method,
      terms: method === 'noGlossary' ? [] : data.terms })
    const times = []
    let result
    for (let j = -1; j < n; j++) {
      const start = performance.now()
      const output = render(request)
      const elapsed = performance.now() - start
      if (j !== -1) times.push(elapsed)
      result = JSON.parse(output)
      if (result.error) throw Error(result.error)
    }
    times.sort((a,b) => a-b)
    results[method] = { ...score(data, result.plan), corrections: result.corrections.length,
      median_ms: Number(times[Math.floor(n/2)].toFixed(2)) }
  }
  console.log(JSON.stringify({ label, words: sourceWords(data).length, trials: n, results }))
}

function generate(length) {
  const parts = ['下面', '我们', '用', ' Fast','API',' 实现','一个','接口。','后面','换成',' Spring',' AI',' 调用','它。','这样','就','可以','了。']
  let state = 42, now = 0
  function draw(max) {
    state = (Math.imul(state,1664525) + 1013904223) >>> 0
    return Math.floor(state / 2 ** 32 * max)
  }
  const words = Array.from({length}, (_, i) => {
    const start_ms = now + (draw(35) ? draw(150) : 750)
    now = start_ms + 95 + draw(410)
    return {text: parts[i % parts.length], start_ms, end_ms: now}
  })
  return {words, terms:['FastAPI','Spring AI'], settings:{max_columns:18,max_ms:4000,pause_ms:650}}
}

const files = process.argv.slice(2)
if (!files.length) {
  benchmark('lesson', JSON.parse(readFileSync(new URL('../examples/lesson.json',import.meta.url))), 7)
  benchmark('seed42',generate(10000),7)
  benchmark('long',generate(50000),3)
} else {
  files.forEach((file,i) => {
    const label = 'sample-' + (i+1)
    try {
      const raw = new TextDecoder('utf-8',{fatal:true}).decode(readFileSync(file))
      const data = readSource(raw,file,checkInput)
      benchmark(label, {...data,
        settings:{ max_columns:18, max_ms:4000, pause_ms:650 },
        terms:['FastAPI','LangGraph','Python','API','SQLite'], repair_ms:20, hold_ms:350,
      },7)
    } catch {
      console.error(label + ' failed input or output validation')
      process.exitCode = 1
    }
  })
}
