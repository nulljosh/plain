// Hero scene, after Keyrate and Plank. The Plain window under the title types a real stretch of this repo
// (ide-files.js) a character at a time, coloured the way the app colours it, with the live count in the footer.
// When it is typed, ⌘S lights and the title goes from Edited to Saved; the readout under the buttons is the CLI
// counting the same text. Loose tokens drift at three depths. Every layer eases toward the scroll position at its
// own speed and leans away from the pointer on desktop. Reduced motion gets a still scene.
(function () {
  var data = window.IDE_FILES; if (!data) return;
  var still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  var el = function (t, c, x) { var e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; };
  var wait = function (ms) { return new Promise(function (r) { setTimeout(r, ms); }); };
  var esc = function (s) { return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); };
  var KW = /\b(import|struct|enum|var|let|init|for|in|where|if|else|return|func|extension|self|true|false|guard|case|static)\b/g;
  function swiftLine(l) {
    var ci = l.indexOf('//'), head = ci < 0 ? l : l.slice(0, ci), tail = ci < 0 ? '' : l.slice(ci);
    return head.split(/("(?:[^"\\]|\\.)*")/).map(function (p, i) {
      return i % 2 ? '<span class="s">' + esc(p) + '</span>' : esc(p).replace(KW, '<span class="k">$1</span>');
    }).join('') + (tail ? '<span class="c">' + esc(tail) + '</span>' : '');
  }
  function mdLine(l) { return /^#{1,6} /.test(l) ? '<span class="h">' + esc(l) + '</span>' : esc(l).replace(/`[^`]+`/g, '<span class="k">$&</span>'); }
  function count(t) {
    var lines = t ? t.split('\n').length : 1, words = t.split(/\s+/).filter(Boolean).length;
    var chars = window.Intl && Intl.Segmenter ? Array.from(new Intl.Segmenter().segment(t)).length : Array.from(t).length;
    var pl = function (v, w) { return v + ' ' + w + (v === 1 ? '' : 's'); };
    return pl(lines, 'line') + ', ' + pl(words, 'word') + ', ' + pl(chars, 'char');
  }

  // stretches short enough to read on the desk: 9 non-empty lines, no images or badges
  var chunks = [];
  data.files.forEach(function (f) {
    var md = /\.md$/.test(f.path), lines = f.text.split('\n').filter(function (l) { return l.trim() && !/^<|^!\[|^<p>|^```/.test(l); })
      .map(function (l) { return l.length > 72 ? l.slice(0, 71) + '…' : l; });
    for (var i = 0; i + 5 <= lines.length; i += 9) chunks.push({ name: f.path.split('/').pop(), md: md, lines: lines.slice(i, i + 9) });
  });
  if (!chunks.length) return;
  chunks.sort(function (a, b) { return (chunks.indexOf(a) % 3) - (chunks.indexOf(b) % 3); });   // neighbours differ

  var board = document.getElementById('board'), ground = document.querySelector('.ground');
  var code, file, state, keys, foot, kind;
  if (board) {
    var ed = board.appendChild(el('div', 'ed')), bar = ed.appendChild(el('div', 'ed-bar'));
    bar.appendChild(el('i')); bar.appendChild(el('i')); bar.appendChild(el('i'));
    file = bar.appendChild(el('b')); state = bar.appendChild(el('span', 'state'));
    keys = bar.appendChild(el('span', 'keys', '⌘S'));
    code = ed.appendChild(el('pre', 'code'));
    var ft = ed.appendChild(el('div', 'ed-ft')); kind = ft.appendChild(el('span')); foot = ft.appendChild(el('span'));
  }
  var cmd = document.getElementById('rCmd'), said = document.getElementById('rSaid');

  var onscreen = true, hero = document.querySelector('.hero');
  if ('IntersectionObserver' in window && hero) new IntersectionObserver(function (es) { onscreen = es[0].isIntersecting; }).observe(hero);
  var awake = function () { return (document.hidden || !onscreen) ? wait(400).then(awake) : Promise.resolve(); };

  function draw(c, lines, caret) {
    code.innerHTML = '';
    lines.forEach(function (l, i) { var d = code.appendChild(el('div')); d.innerHTML = (c.md ? mdLine : swiftLine)(l) || ' '; if (caret && i === lines.length - 1) d.className = 'caret'; });
    var t = lines.join('\n'); foot.textContent = 'UTF-8 · LF   ' + count(t); if (said) said.textContent = count(t);
  }

  function play(c) {
    file.textContent = c.name; state.textContent = '— Edited'; keys.className = 'keys'; kind.textContent = c.md ? 'Markdown' : 'Swift';
    if (cmd) cmd.textContent = 'plain stat ' + c.name;
    if (still) { draw(c, c.lines); state.textContent = '— Saved'; return Promise.resolve(); }
    var typed = [''], q = wait(400);
    c.lines.forEach(function (line, li) {
      for (var i = 0; i < line.length; i++) (function (ch) {
        q = q.then(awake).then(function () { typed[typed.length - 1] += ch; draw(c, typed, true); return wait(ch === ' ' ? 14 : 18 + Math.random() * 26); });
      })(line[i]);
      q = q.then(function () { if (li < c.lines.length - 1) typed.push(''); return wait(110); });
    });
    return q.then(function () { draw(c, typed); keys.className = 'keys on'; return wait(450); })
      .then(function () { keys.className = 'keys'; state.textContent = '— Saved'; return wait(3000); });
  }
  if (board) {
    if (still) play(chunks[0]);
    else (function loop(i) { play(chunks[i % chunks.length]).then(function () { loop(i + 1); }); })(0);
  }

  // loose tokens at three depths; the middle stays clear for the title
  var sky = document.getElementById('sky'), layers = [];
  if (sky) {
    // [token, left %, top %], placed by hand so none touch each other or the words
    var depths = [
      { cls: 'far', size: 34, lag: .3, o: .6, tilt: 6, keys: [['⌘S', 13, 14], ['LF', 3, 33], ['func', 14.5, 45], ['**', 84, 15], ['¶', 95, 31], ['⌘Z', 82.5, 43]] },
      { cls: 'mid', size: 52, lag: .15, o: .85, tilt: 12, keys: [['{ }', 3.5, 12], ['#', 11, 27], ['UTF-8', 90, 13], ['- [ ]', 86, 27]] },
      { cls: 'near', size: 72, lag: -.15, o: 1, tilt: 20, keys: [['.md', 4, 46], ['⌘K', 90, 44]] }
    ];
    var few = innerWidth < 1000;   // no room beside the words: only the two corner keys stay
    depths.forEach(function (d) {
      var layer = sky.appendChild(el('div', 'layer ' + d.cls));
      d.keys.forEach(function (k, i) {
        if (few && !(d.cls === 'mid' && k[2] < 14)) return;
        var t = layer.appendChild(el('span', 'tok', k[0]));
        t.style.cssText = 'left:' + k[1] + '%;top:' + k[2] + '%;--s:' + (few ? 40 : d.size) + 'px;opacity:' + d.o + ';animation-duration:' + (6 + i) + 's;animation-delay:' + (-i * 1.7) + 's';
      });
      layers.push({ layer: layer, lag: d.lag, tilt: d.tilt });
    });
  }

  // parallax, eased toward the target each frame so a flick of the wheel glides; the copy lifts and fades
  var copy = document.querySelector('.hero-copy');
  if (still) return;
  var now = { y: scrollY, px: 0, py: 0 }, goal = { y: scrollY, px: 0, py: 0 }, running = false;
  function frame() {
    var moving = false;
    for (var k in now) { var dd = goal[k] - now[k]; now[k] = Math.abs(dd) < .05 ? goal[k] : now[k] + dd * .12; if (now[k] !== goal[k]) moving = true; }
    var y = now.y;
    if (y < innerHeight * 1.4) {
      if (ground) ground.style.transform = 'translate3d(' + (now.px * 8).toFixed(2) + 'px,' + (y * .06 + now.py * 3).toFixed(2) + 'px,0)';
      layers.forEach(function (L) {
        L.layer.style.transform = 'translate3d(' + (now.px * L.tilt).toFixed(2) + 'px,' + (y * L.lag + now.py * L.tilt * .6).toFixed(2) + 'px,0)';
      });
      if (copy) { copy.style.transform = 'translate3d(0,' + (y * .2).toFixed(2) + 'px,0)'; copy.style.opacity = Math.max(0, 1 - y / (innerHeight * .7)); }
    }
    running = moving;
    if (moving) requestAnimationFrame(frame);
  }
  function kick() { if (!running) { running = true; requestAnimationFrame(frame); } }
  addEventListener('scroll', function () { goal.y = scrollY; kick(); }, { passive: true });
  if (matchMedia('(pointer: fine)').matches) addEventListener('pointermove', function (e) {
    goal.px = -(e.clientX / innerWidth - .5) * 2; goal.py = -(e.clientY / innerHeight - .5) * 2; kick();
  }, { passive: true });
})();
