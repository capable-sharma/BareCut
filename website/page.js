// The working demo, the how-to clips and the film. No libraries.
{
const $ = id => document.getElementById(id);
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const play = v => v.play().catch(() => {});

// Download starts the file and changes nothing on the page. The empty page it loads in the background is how downloads are counted.
document.querySelectorAll('[data-get]').forEach(a => a.addEventListener('click', () => {
  const f = document.createElement('iframe'); f.hidden = true; f.src = 'downloaded.html'; document.body.append(f);
}));

// Demo
const demo = $('demo'), mac = $('mac'), scr = $('scr'), cam = $('cam'), ink = $('ink'), pics = [scr, cam], films = pics.map(p => p.firstElementChild);
let seconds = 0, running = !calm, done = false, spot = { x: .83, y: .7 };
// Where the two pictures go, in parts of the stage's width: left, top, width, height, corner.
const H = 776 / 1440, FULL = [0, 0, 1, H, 0], AWAY = [1.02, H, .05, .05, .025];
let look = 'round', turned = false;
const small = () => look === 'round' || look === 'square' ? (turned ? scr : cam) : null;
const place = () => {
  const s = small();
  let a = FULL, b = AWAY;
  if (look === 'side') { a = [.029, .0925, .646, .354, .014]; b = [.693, .0925, .278, .354, .014]; }
  if (look === 'camera') { a = AWAY; b = FULL; }
  if (s) {
    const size = turned ? [.27, .1455, .01] : look === 'square' ? [.2, .125, .01] : [.14, .14, .07];
    const x = Math.max(.012, Math.min(1 - size[0] - .012, spot.x)), y = Math.max(.03, Math.min(H - size[1] - .012, spot.y * H)), box = [x, y, ...size];
    a = turned ? box : FULL; b = turned ? FULL : box;
  }
  [a, b].forEach((r, i) => {
    const p = pics[i]; p.classList.toggle('small', p === s); p.style.zIndex = r === FULL ? 1 : 2; p.style.opacity = r === AWAY ? 0 : 1;
    ['left', 'top', 'width', 'height', 'borderRadius'].forEach((k, n) => { p.style[k] = r[n] * 100 + 'cqw'; });
  });
};
const run = on => { running = on; films.forEach(v => on ? play(v) : v.pause()); demo.classList.toggle('held-still', !on); $('pause').lastElementChild.textContent = on ? 'Pause' : 'Go on'; $('pause').setAttribute('aria-label', on ? 'Pause' : 'Go on'); };
const pen = on => { mac.classList.toggle('pen', on); $('pen').setAttribute('aria-pressed', on); };
const clock = () => { $('clock').textContent = Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0'); };
const swap = () => {
  if (look === 'round' || look === 'square') turned = !turned; else pick(look === 'camera' ? 'round' : 'camera');
  if (turned) spot = { x: Math.min(spot.x, .68), y: Math.min(spot.y, .68) };
  place();
};
const pick = n => { look = n; turned = false; spot = { x: n === 'square' ? .77 : .83, y: .7 }; document.querySelectorAll('[data-look]').forEach(b => b.setAttribute('aria-pressed', b.dataset.look === n)); place(); };
$('switch').onclick = swap;
$('pause').onclick = () => run(!running);
$('pen').onclick = () => pen($('pen').getAttribute('aria-pressed') !== 'true');
$('stop').onclick = () => {
  done = !done; demo.classList.toggle('done', done); pen(false); run(!done);
  $('stop').setAttribute('aria-label', done ? 'Record again' : 'Stop'); $('stop').firstElementChild.textContent = done ? 'Record again' : 'Stop';
  if (!done) { seconds = 0; clock(); }
};

// The menu behind the red dot
const menu = $('menu'), dot = $('dot');
const open = on => { menu.classList.toggle('open', on); dot.setAttribute('aria-expanded', on); if (on) demo.classList.add('used'); };
dot.onclick = () => { pen(false); open(!menu.classList.contains('open')); };
document.querySelectorAll('[data-look]').forEach(b => { b.onclick = () => pick(b.dataset.look); });
document.querySelectorAll('[data-what]').forEach(b => { b.onclick = () => document.querySelectorAll('[data-what]').forEach(o => o.setAttribute('aria-pressed', o === b)); });
$('rec').onclick = () => { open(false); if (done) $('stop').click(); else { seconds = 0; clock(); run(true); } };
document.addEventListener('pointerdown', e => { if (!menu.contains(e.target) && !dot.contains(e.target)) open(false); });
document.addEventListener('keydown', e => { if (e.key === 'Escape' && menu.classList.contains('open')) { open(false); dot.focus(); } });
setInterval(() => { if (running && !document.hidden) { seconds++; clock(); } }, 1000);

// Drag the small picture
mac.addEventListener('pointerdown', e => {
  const s = small();
  if (!s || !s.contains(e.target) || done) return;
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

// How-to clips: one fades into the next, until the person pauses. Two players take turns, so there is never a gap.
const steps = [...document.querySelectorAll('#steps button')], reel = [...document.querySelectorAll('.show video')];
let step = 0, seen = false, front = 0;
const load = (v, i) => { const n = steps[i].dataset.clip; if (v.dataset.n === n) return; v.dataset.n = n; v.poster = `video/${n}.jpg`; v.src = `video/${n}.mp4`; v.preload = 'auto'; v.load(); };
const go = (i, start) => {
  if (i === step) { reel[front].currentTime = 0; if (start) play(reel[front]); return; }
  step = i; steps.forEach((b, k) => k === i ? b.setAttribute('aria-current', 'true') : b.removeAttribute('aria-current'));
  const old = reel[front], now = reel[front = 1 - front];
  load(now, i); const ready = now.readyState > 1 && now.currentTime === 0; if (!ready && now.readyState) now.currentTime = 0;
  const swapIn = () => { if (now !== reel[front]) return; now.classList.add('on'); old.classList.remove('on'); setTimeout(() => { if (old !== reel[front]) { old.pause(); load(old, (step + 1) % steps.length); } }, 500); };
  ready ? swapIn() : now.addEventListener('canplay', swapIn, { once: true });
  if (start) play(now);
};
steps[0].setAttribute('aria-current', 'true'); reel[0].dataset.n = 'start';
steps.forEach((b, i) => { b.onclick = () => go(i, true); });
reel.forEach(v => v.addEventListener('ended', () => { if (v === reel[front]) go((step + 1) % steps.length, true); }));
new IntersectionObserver(([e]) => { seen = e.isIntersecting; if (seen) load(reel[1 - front], (step + 1) % steps.length); if (calm) return; seen ? play(reel[front]) : reel[front].pause(); }, { threshold: .4 }).observe(reel[0].parentElement);
new IntersectionObserver(([e]) => { if (running) films.forEach(v => e.isIntersecting ? play(v) : v.pause()); }).observe(mac);

// The moving pictures further down play while they are on the screen.
if (!calm) document.querySelectorAll('[data-loop]').forEach(v => new IntersectionObserver(([e]) => { e.isIntersecting ? play(v) : v.pause(); }, { threshold: .3 }).observe(v));
const duck = $('duck'), hear = $('hear');
const sound = on => { duck.muted = !on; hear.setAttribute('aria-pressed', on); hear.lastElementChild.textContent = on ? 'Sound off' : 'Hear it'; };
hear.onclick = () => { const on = duck.muted; sound(on); if (on) { duck.currentTime = 0; play(duck); } };
new IntersectionObserver(([e]) => { if (!e.isIntersecting) sound(false); }).observe(duck);

// The camera moves aside when the pointer comes near, like in BareCut.
const pad = $('dodge'), bub = $('bub');
let moving = 0;
const near = e => {
  if (Date.now() < moving) return;
  const r = bub.getBoundingClientRect(), d = Math.hypot(e.clientX - (r.left + r.width / 2), e.clientY - (r.top + r.height / 2));
  if (d < r.width * .85) { bub.classList.toggle('left'); moving = Date.now() + 700; }
};
// A mouse moves near it; on a phone or tablet, a tap near it does the same.
pad.addEventListener('pointermove', near);
pad.addEventListener('pointerdown', near);

// Questions open and close smoothly
const unfold = (d, on) => {
  const box = d.lastElementChild, from = d.open ? box.offsetHeight : 0;
  d.classList.toggle('open', on); d.moving?.cancel(); d.open = true;
  const m = d.moving = box.animate({ height: [from + 'px', (on ? box.scrollHeight : 0) + 'px'], opacity: on ? [.2, 1] : [1, 0] }, { duration: calm ? 0 : 340, easing: 'cubic-bezier(.3,.8,.3,1)' });
  m.onfinish = () => { d.open = on; d.moving = null; };
};
const asks = [...document.querySelectorAll('.ask details')];
asks.forEach(d => d.firstElementChild.addEventListener('click', e => { e.preventDefault(); const on = !d.classList.contains('open'); asks.forEach(o => { if (o !== d && o.classList.contains('open')) unfold(o, false); }); unfold(d, on); }));
const wanted = () => { const d = location.hash.length > 1 && document.getElementById(location.hash.slice(1)); if (d && asks.includes(d)) { if (!d.classList.contains('open')) unfold(d, true); d.scrollIntoView({ block: 'center' }); } };
addEventListener('hashchange', wanted); wanted();

// The film, with sound, only when asked
const film = $('film'), big = film.firstElementChild;
film.lastElementChild.onclick = () => { film.lastElementChild.remove(); big.controls = true; big.focus(); play(big); };
}
