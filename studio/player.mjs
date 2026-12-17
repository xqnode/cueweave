const el = id => document.getElementById(id)
export function clock(ms) {
  const hours = Math.floor(ms / 3600000)
  return (hours ? hours + ':' : '') + new Date(ms).toISOString().slice(14, 23)
}
function active(cues, ms) {
  let lo = 0, hi = cues.length
  while (lo < hi) {
    const mid = (lo + hi) >> 1
    if (cues[mid].end_ms <= ms) lo = mid + 1
    else hi = mid
  }
  return cues[lo]?.start_ms <= ms ? lo : -1
}

export function player(notify) {
  const video = el('video'), seek = el('seek')
  let before = [], after = [], baseline = false, mediaUrl = '', request = 0
  let ms = 0, origin = 0, last = '', max = 0
  function draw(at, force = false) {
    ms = Math.min(max, Math.max(0, Math.round(at)))
    seek.value = ms
    el('clock').textContent = clock(ms)
    const i = active(before, ms), j = active(after, ms)
    const key = [i, j, baseline].join()
    if (!force && last === key) return
    last = key
    const a = before[i]?.lines.join('\n'), b = after[j]?.lines.join('\n')
    el('before').querySelector('span').textContent = a || '静音间隔'
    el('after').querySelector('span').textContent = b || '静音间隔'
    const caption = el('captions')
    caption.style.fontSize = ''
    caption.textContent = (baseline ? a : b) || ''
    if (caption.scrollWidth > el('screen').clientWidth * .9) {
      caption.style.fontSize = (parseFloat(getComputedStyle(caption).fontSize) * el('screen').clientWidth * .9 / caption.scrollWidth) + 'px'
    }
    document.querySelector('#rows .active')?.classList.remove('active')
    el('cue-' + j)?.classList.add('active')
  }
  function pause() {
    cancelAnimationFrame(request)
    request = 0
    video.pause()
    el('play').textContent = '▶'
    el('play').setAttribute('aria-label','播放')
  }
  function jump(t) {
    t = Math.min(max, t)
    if (mediaUrl && video.readyState) video.currentTime = Math.min(t/1000,video.duration)
    origin = performance.now() - t
    draw(t, true)
  }
  function range() {
    max = Number.isFinite(video.duration) && mediaUrl ? Math.round(video.duration * 1000)
      : Math.max(before.at(-1)?.end_ms ?? 0, after.at(-1)?.end_ms ?? 0)
    seek.max = max
    el('duration').textContent = clock(max)
  }
  function tick() {
    draw(mediaUrl ? video.currentTime*1000 : performance.now()-origin)
    if (ms >= max || video.ended && mediaUrl) pause()
    else request = requestAnimationFrame(tick)
  }
  el('play').onclick = () => {
    if (request) return pause()
    if (ms >= max || mediaUrl && video.ended) jump(0)
    if (mediaUrl) video.play().catch(e => {
      if (e.name !== 'AbortError') { pause(); notify('无法播放此视频，请选择浏览器支持的本地视频。') }
    })
    origin = performance.now() - ms
    el('play').textContent = 'Ⅱ'
    el('play').setAttribute('aria-label','暂停')
    request = requestAnimationFrame(tick)
  }
  seek.oninput = () => jump(Number(seek.value))
  function toggle(flag) {
    baseline = flag
    el('mode').textContent = flag ? '基准' : '优化后'
    el('before').setAttribute('aria-pressed', flag)
    el('after').setAttribute('aria-pressed', !flag)
    draw(ms,true)
  }
  el('before').onclick = () => toggle(true)
  el('after').onclick = () => toggle(false)
  function removeVideo() {
    pause()
    if (mediaUrl) URL.revokeObjectURL(mediaUrl)
    mediaUrl = ''
    video.removeAttribute('src')
    video.load()
    video.hidden = true
    el('movie').textContent = '＋ 本地视频'
    range()
    jump(Math.min(max,ms))
  }
  el('movie').onclick = () => mediaUrl ? removeVideo() : el('media').click()
  el('media').onchange = e => {
    const file = e.target.files[0]
    if (!file) return
    e.target.value = ''
    pause()
    mediaUrl = URL.createObjectURL(file)
    video.src = mediaUrl
    video.hidden = false
    el('movie').textContent = '移除视频'
    video.onloadedmetadata = () => { range(); jump(ms); notify('') }
    video.onerror = () => {
      if (!mediaUrl) return
      removeVideo()
      notify('浏览器无法解码该文件，请改用 MP4 或 WebM。')
    }
  }
  new ResizeObserver(() => draw(ms,true)).observe(el('screen'))
  return {
    jump, pause, removeVideo, refresh:() => draw(ms,true),
    set(a,b,reset) {
      pause()
      before = a
      after = b
      range()
      if (reset) toggle(false)
      jump(reset ? b[0].start_ms + Math.min(750,(b[0].end_ms-b[0].start_ms)/2) : Math.min(ms,max))
    }
  }
}
