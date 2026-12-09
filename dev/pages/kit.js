/* Markup:
   <figure class="shot"><img src="a.jpg" alt="..."><figcaption>...</figcaption></figure>
   <figure class="compare"><img src="before.jpg" alt="..."><img src="after.jpg" alt="..."><figcaption>...</figcaption></figure> */
{
  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text) e.textContent = text; return e };
  const close = v => { v.classList.remove('full'); document.body.style.overflow = ''; v.querySelector('.fs').textContent = 'Full screen' };
  const toggle = v => {
    if (v.classList.contains('full')) { close(v); if (document.fullscreenElement) document.exitFullscreen().catch(() => {}); return }
    const img = v.querySelector('img');
    if (img.naturalWidth) v.style.setProperty('--ar', img.naturalWidth / img.naturalHeight);
    v.classList.add('full'); document.body.style.overflow = 'hidden'; v.querySelector('.fs').textContent = 'Close';
    // real full screen where the viewer allows it; otherwise it fills the page
    v.requestFullscreen?.().catch(() => {});
  };
  for (const f of document.querySelectorAll('figure.shot, figure.compare')) {
    const imgs = [...f.querySelectorAll('img')], v = el('div', 'view'), st = el('div', 'stage');
    f.prepend(v); v.append(st); st.append(...imgs);
    if (f.classList.contains('compare')) {
      imgs[1].classList.add('after');
      const r = el('input'); r.type = 'range'; r.min = 0; r.max = 100; r.step = .1; r.value = 50; r.setAttribute('aria-label', 'Before and after');
      r.oninput = () => st.style.setProperty('--cut', r.value + '%');
      st.append(r, el('div', 'bar'), el('span', 'tag b', 'Before'), el('span', 'tag a', 'After'));
    } else st.onclick = () => toggle(v);
    const b = el('button', 'fs', 'Full screen'); b.type = 'button'; b.onclick = () => toggle(v); v.append(b);
  }
  addEventListener('keydown', e => { if (e.key === 'Escape') document.querySelectorAll('.view.full').forEach(close) });
  document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement) document.querySelectorAll('.view.full').forEach(close) });
}
