import { render, checkInput } from './engine.mjs'
import { readSource, profiles } from './input.mjs'
import { player, clock } from './player.mjs'
import { lesson } from './lesson.mjs'

const el = id => document.getElementById(id)
const notify = text => {
  el('error').hidden = !text
  el('error').textContent = text
}
const view = player(text => {
  el('video-error').hidden = !text
  el('video-error').textContent = text
})
const labels = { short_ms:'过短', long_ms:'过长', wide_line:'超宽', fast_columns_per_second:'阅读过快' }
let source, name, output, filtered = false, visible = 50, pending, revision = 0
const controls = ['srt','vtt','report']
const settingsControls = ['width','length','repair','terms',...Object.keys(profiles)]
function clearResult(status) {
  output = null
  for (const id of [...controls,'before','after','filter']) el(id).disabled = true
  el('filter').textContent = '暂无字幕'
  el('rows').replaceChildren()
  el('more').hidden = true
  el('hint').textContent = ''
  view.set([], [], false)
  el('stats').textContent = status
}
function run(data) {
  const result = JSON.parse(render(JSON.stringify(data)))
  if (result.error) throw Error(result.error)
  return result
}
function rows() {
  const {cues,review} = output.plan
  const notes = new Map()
  function note(n, text) {
    if (!notes.has(n)) notes.set(n, new Set())
    notes.get(n).add(text)
  }
  for (const r of review) note(r.cue - 1, labels[r.code] + ' ' + r.observed + ' / ' + r.target)
  let j = 0
  for (const change of output.corrections) {
    while (j < cues.length && cues[j].limit <= change.index) j++
    note(j, '时间已调整')
  }
  el('filter').textContent = filtered ? '查看全部' : '只看待复查 (' + notes.size + ')'
  el('filter').setAttribute('aria-pressed',filtered)
  const frag = document.createDocumentFragment()
  let count = 0
  for (const [i,c] of cues.entries()) {
    if (filtered && !notes.has(i)) continue
    if (++count > visible) break
    const row = document.createElement('button')
    row.id = 'cue-' + i
    row.onclick = () => { view.pause(); view.jump(c.start_ms) }
    for (const [tag, text] of [['small','#'+(i+1)],['time',clock(c.start_ms)+' – '+clock(c.end_ms)],
      ['span',c.lines.join('\n')],['em',[...(notes.get(i) ?? [])].join(' · ')]]) {
      const part = document.createElement(tag)
      part.textContent = text
      row.append(part)
    }
    frag.append(row)
  }
  el('more').hidden = count <= visible
  el('rows').replaceChildren(count ? frag : '当前没有待复查的字幕。')
  view.refresh()
}
function processSource(reset = false) {
  clearTimeout(pending)
  try {
    const terms = el('terms').value.split(/[，,\n]/).map(t=>t.trim()).filter(Boolean)
    const settings = {pause_ms:650,...source.settings,max_columns:+el('width').value,max_ms:+el('length').value}
    const request = {...source, settings, terms}
    if (!source.blocks) request.strategy = 'optimal'
    if (!source.blocks) request.repair_ms = el('repair').checked ? source.repair_ms || 20 : 0
    const result = run(request)
    const baseline = source.blocks ? source.blocks.map(b=>({...b,lines:[b.parts.join('')]}))
      : run({...request,terms:[],strategy:'greedy'}).plan.cues
    const firstLoad = !output
    output = result
    el('hint').textContent = source.blocks ? '基准为原段单行文本。优化仅改变换行，保留所有时间码。'
      : '点击切换预览。基准使用贪心分段，不使用词表。优化后采用动态规划和当前词表。'
    el('stats').textContent = `${result.plan.cues.length} 条字幕 · ${result.plan.review.length} 项提醒 · ${result.corrections.length} 处时间调整`
    for (const id of [...controls,'before','after','filter']) el(id).disabled = false
    notify('')
    view.set(baseline,result.plan.cues,reset || firstLoad)
    rows()
  } catch (e) {
    clearResult('设置未生效')
    notify('未生成字幕。' + e.message + '。请检查输入或时间修复开关。')
  }
}
function settingsText() {
  el('columns').textContent = el('width').value + ' 列'
  el('seconds').textContent = Number(el('length').value)/1000 + ' 秒'
}
function load(data, file) {
  clearTimeout(pending)
  source = data
  name = file
  filtered = false
  visible = 50
  el('frame').classList.remove('tall')
  for (const id in profiles) el(id).setAttribute('aria-pressed',id==='landscape')
  el('title').textContent = name
  el('meta').textContent = data.blocks ? 'SRT · 时间锁定' : '逐词时间戳'
  for (const id of settingsControls) el(id).disabled = false
  el('width').value = data.settings?.max_columns ?? 32
  el('length').value = data.settings?.max_ms ?? 5000
  el('repair').disabled = !!data.blocks
  el('repair').checked = !!data.repair_ms
  el('repair').parentElement.lastChild.textContent = '修复轻微时间误差（≤ ' + (data.repair_ms || 20) + ' ms）'
  el('terms').value = Array.isArray(data.terms) ? data.terms.join(', ') : ''
  settingsText()
  processSource(true)
}
function update() {
  if (!source) return
  controls.forEach(id => el(id).disabled = true)
  settingsText()
  clearTimeout(pending)
  pending = setTimeout(() => processSource(), 120)
}
for (const id in profiles) el(id).onclick = () => {
  el('frame').classList.toggle('tall',id==='portrait')
  for (const key in profiles) el(key).setAttribute('aria-pressed',key===id)
  el('width').value = profiles[id]
  update()
}
for (const id of ['width','length','repair','terms']) el(id).oninput = update
el('filter').onclick = () => { filtered = !filtered; visible = 50; rows() }
el('more').onclick = () => { visible+=50; rows() }
el('open').onclick = () => el('input').click()
el('input').onchange = async e => {
  const file = e.target.files[0]
  if (!file) return
  const current = ++revision
  e.target.value = ''
  clearTimeout(pending)
  source = null
  clearResult('正在读取文件…')
  notify('')
  el('title').textContent = file.name
  el('meta').textContent = ''
  el('terms').value = ''
  for (const id of settingsControls) el(id).disabled = true
  try {
    if (file.size > 8*1024*1024) throw Error('请在命令行处理超过 8 MiB 的文件。')
    const raw = new TextDecoder('utf-8',{fatal:true}).decode(await file.arrayBuffer())
    if (current !== revision) return
    const data = readSource(raw,file.name,checkInput)
    if (data.strategy !== undefined && data.strategy !== 'optimal') throw Error('网页只支持 optimal 优化导出，其他策略请使用 CLI。')
    if (!data.blocks && !data.words && !data.segments) throw Error('缺少逐词时间戳。')
    if (data.terms !== undefined && (!Array.isArray(data.terms) ||
        data.terms.some(t=>typeof t !== 'string' || !t.trim() || /[，,\n]/.test(t)))) {
      throw Error('网页词表仅支持不含逗号和换行的非空字符串。')
    }
    load(data,file.name)
  } catch (err) {
    if (current !== revision) return
    el('stats').textContent = '未导入文件'
    notify('未导入文件。' + err.message)
  }
}
el('reset').onclick = () => { ++revision; view.removeVideo(); load(lesson, 'lesson.json') }
for (const id of controls) el(id).onclick = () => {
  const report = id === 'report'
  const content = report ? JSON.stringify({...output.plan,corrections:output.corrections},null,2) : output[id]
  const a = document.createElement('a')
  a.href = URL.createObjectURL(new Blob([content],{type:report?'application/json':'text/plain;charset=utf-8'}))
  a.download = name.replace(/\.[^.]+$/,'') + '.cueweave.' + (report?'json':id)
  a.click()
  setTimeout(() => URL.revokeObjectURL(a.href),30000)
}
load(lesson,'lesson.json')
