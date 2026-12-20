// The working demo, the how-to clips and the film. No libraries.
{
const $ = id => document.getElementById(id);
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const play = v => v.play().catch(() => {});

// Version next to the download button. Written by "Make website files.command".
fetch('download/version.json').then(r => r.ok ? r.json() : null).then(v => {
  if (v && /^[\d.]+$/.test(v.version)) document.querySelectorAll('[data-version]').forEach(e => { e.textContent = ' ' + v.version; });
}).catch(() => {});

// Demo
const demo = $('demo'), mac = $('mac'), scr = $('scr'), cam = $('cam'), ink = $('ink'), pics = [scr, cam], films = pics.map(p => p.firstElementChild);
let seconds = 0, running = !calm, done = false, spot = { x: .83, y: .7 };
const small = () => cam.classList.contains('small') ? cam : scr;
const place = () => {
  const s = small(), w = mac.clientWidth, h = mac.clientHeight, sw = w * (s === cam ? .14 : .27), sh = w * (s === cam ? .14 : .1455);
  const x = Math.max(.012 * w, Math.min(w - sw - .012 * w, spot.x * w)), y = Math.max(.012 * w, Math.min(h - sh - .012 * w, spot.y * h));
  pics.forEach(p => { p.style.left = p === s ? x + 'px' : ''; p.style.top = p === s ? y + 'px' : ''; });
};
const run = on => { running = on; films.forEach(v => on ? play(v) : v.pause()); demo.classList.toggle('held-still', !on); $('pause').lastElementChild.textContent = on ? 'Pause' : 'Go on'; $('pause').setAttribute('aria-label', on ? 'Pause' : 'Go on'); };
const pen = on => { mac.classList.toggle('pen', on); $('pen').setAttribute('aria-pressed', on); };
const clock = () => { $('clock').textContent = Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0'); };
const swap = () => {
  pics.forEach(p => { p.classList.toggle('small'); p.classList.toggle('big'); });
  if (small() === scr) spot = { x: Math.min(spot.x, .68), y: Math.min(spot.y, .68) };
  place();
};
$('switch').onclick = swap;
$('pause').onclick = () => run(!running);
$('pen').onclick = () => pen($('pen').getAttribute('aria-pressed') !== 'true');
$('stop').onclick = () => {
  done = !done; demo.classList.toggle('done', done); pen(false); run(!done);
  $('stop').setAttribute('aria-label', done ? 'Record again' : 'Stop'); $('stop').firstElementChild.textContent = done ? 'Record again' : 'Stop';
  if (!done) { seconds = 0; clock(); }
};
setInterval(() => { if (running && !document.hidden) { seconds++; clock(); } }, 1000);

// Drag the small picture
mac.addEventListener('pointerdown', e => {
  const s = small();
  if (!s.contains(e.target) || done) return;
  const r = s.getBoundingClientRect(), m = mac.getBoundingClientRect(), dx = e.clientX - r.left, dy = e.clientY - r.top;
  s.setPointerCapture(e.pointerId); s.classList.add('held');
  const move = v => { spot = { x: (v.clientX - dx - m.left) / m.width, y: (v.clientY - dy - m.top) / m.height }; place(); };
  const up = () => { s.classList.remove('held'); s.removeEventListener('pointermove', move); s.removeEventListener('pointerup', up); s.removeEventListener('pointercancel', up); };
  s.addEventListener('pointermove', move); s.addEventListener('pointerup', up); s.addEventListener('pointercancel', up);
});

// The neon pen. Each line fades by itself.
const c = ink.getContext('2d'); let lines = [], drawing = null, busy = false;
const size = () => { const d = Math.min(devicePixelRatio || 1, 2); ink.width = mac.clientWidth * d; ink.height = mac.clientHeight * d; c.setTransform(d, 0, 0, d, 0, 0); place(); };
const draw = () => {
  const now = performance.now(), w = mac.clientWidth, k = Math.max(.55, w / 1200);
  c.clearRect(0, 0, w, mac.clientHeight); lines = lines.filter(l => !l.end || now - l.end < 2600);
  for (const l of lines) {
    c.globalAlpha = l.end ? Math.min(1, (2600 - (now - l.end)) / 900) : 1; c.lineCap = c.lineJoin = 'round';
    for (const [col, wide, glow] of [['rgba(255,20,147,.35)', 18, 0], ['#ff1493', 8, 18], ['#ffe9f5', 3, 0]]) {
      c.strokeStyle = col; c.lineWidth = wide * k; c.shadowBlur = glow * k; c.shadowColor = '#ff1493'; c.beginPath();
      l.p.forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y));
      if (l.p.length === 1) c.lineTo(l.p[0][0] + .1, l.p[0][1]);
      c.stroke();
    }
  }
  c.globalAlpha = 1; c.shadowBlur = 0;
  if (lines.length) requestAnimationFrame(draw); else busy = false;
};
const at = e => { const r = ink.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top]; };
ink.addEventListener('pointerdown', e => { ink.setPointerCapture(e.pointerId); drawing = { p: [at(e)] }; lines.push(drawing); if (!busy) { busy = true; draw(); } });
ink.addEventListener('pointermove', e => { if (drawing) drawing.p.push(at(e)); });
for (const n of ['pointerup', 'pointercancel']) ink.addEventListener(n, () => { if (drawing) { drawing.end = performance.now(); drawing = null; } });
const sizes = new ResizeObserver(size); sizes.observe(mac);

// On a narrow screen the controls sit under the picture, where they are easy to press.
const narrow = matchMedia('(max-width: 820px)');
const park = () => (narrow.matches ? demo : mac).append($('strip'));
narrow.addEventListener('change', park); park();
run(!calm);

// How-to clips: one after the other, until the person pauses.
const clip = $('clip'), steps = [...document.querySelectorAll('#steps button')]; let step = 0, seen = false, held = calm;
const show = (i, go) => {
  step = i; steps.forEach((b, k) => { k === i ? b.setAttribute('aria-current', 'true') : b.removeAttribute('aria-current'); b.parentElement.lastElementChild.style.width = 0; });
  const n = steps[i].dataset.clip; clip.poster = `video/${n}.jpg`; clip.src = `video/${n}.mp4`; if (go) play(clip);
};
const label = () => { $('hold').textContent = held ? 'Play' : 'Pause'; };
steps.forEach((b, i) => { b.onclick = () => { held = false; label(); show(i, true); }; });
$('hold').onclick = () => { held = !held; label(); held ? clip.pause() : play(clip); };
clip.addEventListener('ended', () => show((step + 1) % steps.length, !held));
clip.addEventListener('timeupdate', () => { if (clip.duration) steps[step].parentElement.lastElementChild.style.width = 100 * clip.currentTime / clip.duration + '%'; });
new IntersectionObserver(([e]) => { seen = e.isIntersecting; if (held) return; seen ? play(clip) : clip.pause(); }, { threshold: .4 }).observe(clip);
show(0, false); label();
new IntersectionObserver(([e]) => { if (running) films.forEach(v => e.isIntersecting ? play(v) : v.pause()); }).observe(mac);

// The film, with sound, only when asked
const film = $('film'), big = film.firstElementChild;
film.lastElementChild.onclick = () => { film.lastElementChild.remove(); big.controls = true; big.focus(); play(big); };
}
