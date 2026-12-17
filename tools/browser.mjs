// Optional UI checks. Keep browser tooling separate from the zero-dependency CLI.
import { createServer } from 'node:http'
import { readFile } from 'node:fs/promises'
import { createRequire } from 'node:module'
import assert from 'node:assert/strict'
import { once } from 'node:events'
const { chromium } = createRequire(import.meta.url)('playwright')
const mime = { html:'text/html', css:'text/css', mjs:'text/javascript', svg:'image/svg+xml' }
const server = createServer(async (req,res) => {
  try {
    const file = req.url.slice(1) || 'index.html'
    if (!/^[a-z]+\.(html|mjs|css|svg)$/.test(file)) throw Error('Unknown asset')
    const bytes = await readFile('_build/site/' + file)
    res.writeHead(200,{'Content-Type':mime[file.split('.')[1]] + '; charset=utf-8'})
    res.end(bytes)
  } catch { res.writeHead(404); res.end() }
})
server.listen(0,'127.0.0.1')
await once(server, 'listening')
const url = 'http://127.0.0.1:' + server.address().port + '/'
let browser
try {
  browser = await chromium.launch({channel:process.env.BROWSER_CHANNEL || 'chrome',headless:true})
  for (const width of [1360,390]) await check(width)
} finally {
  await browser?.close()
  server.close()
}

async function check(width) {
  const page = await browser.newPage({viewport:{width,height:900},acceptDownloads:true})
  page.setDefaultTimeout(5000)
  const errors = []
  page.on('pageerror',e=>errors.push(e.message))
  page.on('request',r=>{ if (!r.url().startsWith(url) && !r.url().startsWith('blob:')) errors.push(r.url()) })
  await page.goto(url)
  const q = id => page.locator('#'+id)
  await q('cue-2').waitFor()
  assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
  await page.screenshot({path:'_build/view-'+width+'.png',fullPage:true})
  assert.match(await q('captions').innerText(),/FastAPI\n/)
  await q('before').click()
  assert.match(await q('captions').innerText(),/Fast\nAPI/)
  await q('after').click()
  await q('cue-1').click()
  assert.match(await q('captions').innerText(),/Spring AI/)
  await q('filter').click()
  assert.equal(await page.locator('#rows button').count(),1)
  await q('filter').click()
  await q('terms').fill('')
  await page.waitForFunction(()=>document.querySelector('#captions').innerText.includes('Spring\nAI'))
  await q('portrait').click()
  assert.equal(await q('width').inputValue(),'18')
  await page.waitForFunction(()=>!document.querySelector('#srt').disabled)
  await q('input').setInputFiles({ name:'bad.json',mimeType:'application/json',buffer:Buffer.from('{') })
  await q('error').waitFor()
  await checkEmpty(page,q)
  await q('reset').click()
  await q('cue-2').waitFor()
  // Reject an upload synchronously while a settings update is queued.
  await page.evaluate(() => {
    document.querySelector('#width').dispatchEvent(new Event('input'))
    const files = new DataTransfer()
    files.items.add(new File([new Uint8Array(8*1024*1024+1)], 'large.json'))
    const input = document.querySelector('#input')
    input.files = files.files
    input.dispatchEvent(new Event('change'))
  })
  await page.waitForTimeout(200)
  assert.match(await q('error').innerText(),/8 MiB/)
  await checkEmpty(page,q)
  await invalidImport(page,q)
  await q('input').setInputFiles('examples/locked.srt')
  await q('error').waitFor({state:'hidden'})
  await q('portrait').click()
  await page.waitForFunction(()=>!document.querySelector('#srt').disabled)
  for (const id of ['srt','vtt','report']) {
    const [download] = await Promise.all([page.waitForEvent('download'),q(id).click()])
    const text = await readFile(await download.path(),'utf8')
    if (id==='report') assert.equal(JSON.parse(text).cues[1].start_ms,3050)
    else assert.ok(text.includes('00:00:03'+(id==='srt'?',':'.')+'050'))
  }
  await q('input').setInputFiles('examples/lesson.json')
  await q('cue-2').waitFor()
  if (process.env.TEST_VIDEO) {
    await q('media').setInputFiles(process.env.TEST_VIDEO)
    await page.waitForFunction(()=>document.querySelector('video').readyState>=2)
    await q('cue-1').click()
    assert.ok(Math.abs(await q('video').evaluate(v=>v.currentTime)-3.28)<0.05)
    await q('movie').click()
    assert.ok(await q('video').isHidden())
  }
  const start = Number(await q('seek').inputValue())
  await q('play').click()
  await page.waitForFunction(from=>+document.querySelector('#seek').value > from+200,start)
  await q('play').click()
  await page.reload()
  await q('cue-2').waitFor()
  assert.deepEqual(errors,[])
  console.log('Browser interactions passed at '+width+' px')
  await page.close()
}

async function checkEmpty(page,q) {
  for (const id of ['srt','vtt','report','before','after','filter']) assert.ok(await q(id).isDisabled(),id)
  assert.equal(await page.locator('#rows button').count(),0)
  assert.equal(await q('captions').innerText(),'')
}

async function invalidImport(page,q) {
  const words = [{text:'A',start_ms:0,end_ms:1001},{text:'B',start_ms:1000,end_ms:2000}]
  const upload = obj => q('input').setInputFiles({name:'new.json',mimeType:'application/json',buffer:Buffer.from(JSON.stringify(obj))})
  await upload({words})
  await page.waitForFunction(()=>document.querySelector('#error').textContent.includes('overlap'))
  assert.equal(await q('title').innerText(),'new.json')
  await checkEmpty(page,q)
  await q('repair').check()
  await q('cue-0').waitFor()
  assert.equal(await q('captions').innerText(),'AB')
  await upload({words,strategy:'fixed'})
  await q('error').waitFor()
  assert.match(await q('error').innerText(),/optimal/)
  await checkEmpty(page,q)
  await upload({words,settings:false})
  await page.waitForFunction(()=>document.querySelector('#error').textContent.includes('settings'))
  await checkEmpty(page,q)
}
