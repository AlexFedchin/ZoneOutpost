/* Markup:
   <figure class="shot"><img src="a.jpg" alt="..."><figcaption>...</figcaption></figure>
   <figure class="shot"><video src="a.mp4" muted loop playsinline preload="metadata" aria-label="..."></video><figcaption>...</figcaption></figure>
   (two videos in a compare figure work too)
   <figure class="compare"><img src="before.jpg" alt="..."><img src="after.jpg" alt="..."><figcaption>...</figcaption></figure> */
{
  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e };
  const close = v => { v.classList.remove('full'); document.body.style.overflow = ''; v.querySelector('.fs').textContent = 'Full screen' };
  const toggle = v => {
    if (v.classList.contains('full')) { close(v); if (document.fullscreenElement) document.exitFullscreen().catch(() => {}); return }
    const img = v.querySelector('img, video'), w = img.naturalWidth || img.videoWidth;
    if (w) v.style.setProperty('--ar', w / (img.naturalHeight || img.videoHeight));
    v.classList.add('full'); document.body.style.overflow = 'hidden'; v.querySelector('.fs').textContent = 'Close';
    // real full screen where the viewer allows it; otherwise it fills the page
    v.requestFullscreen?.().catch(() => {});
  };
  for (const f of document.querySelectorAll('figure.shot, figure.compare')) {
    const imgs = [...f.querySelectorAll('img, video')], v = el('div', 'view'), st = el('div', 'stage');
    f.prepend(v); v.append(st); st.append(...imgs);
    if (f.classList.contains('compare')) {
      imgs[1].classList.add('after');
      const r = el('input'); r.type = 'range'; r.min = 0; r.max = 100; r.step = .1; r.value = 50; r.setAttribute('aria-label', 'Before and after');
      r.oninput = () => st.style.setProperty('--cut', r.value + '%');
      st.append(r, el('div', 'bar'), el('span', 'tag b', 'Before'), el('span', 'tag a', 'After'));
    } else st.onclick = () => toggle(v);
    const b = el('button', 'fs', 'Full screen'); b.type = 'button'; b.onclick = () => toggle(v); v.append(b);
  }
  // recordings play only while on screen
  const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const seen = new IntersectionObserver(es => es.forEach(e => e.isIntersecting && !still ? e.target.play().catch(() => {}) : e.target.pause()));
  document.querySelectorAll('figure video').forEach(x => { x.muted = true; seen.observe(x); if (still) x.controls = true });
  // before and after stay in step
  document.querySelectorAll('figure.compare').forEach(f => {
    const [a, b] = f.querySelectorAll('video');
    if (b) a.addEventListener('timeupdate', () => { if (Math.abs(a.currentTime - b.currentTime) > .12 && a.currentTime < b.duration) b.currentTime = a.currentTime });
  });
  addEventListener('keydown', e => { if (e.key === 'Escape') document.querySelectorAll('.view.full').forEach(close) });
  document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement) document.querySelectorAll('.view.full').forEach(close) });
}
