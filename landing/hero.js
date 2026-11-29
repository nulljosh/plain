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
    var seed = 7, rnd = function () { return (seed = (seed * 16807) % 2147483647) / 2147483647; };
    var few = innerWidth < 600;
    var words = ['#', '**', '⌘S', '.txt', '.md', '.swift', 'UTF-8', 'LF', '¶', '⌘Z', '- [ ]', '`code`', '>', '⌘↩', 'CRLF', '⌘J', 'func', '—', '“ ”', '⌘L', '¶', '{ }'];
    var depths = [
      { cls: 'far', n: 12, size: 22, lag: .7, o: .45, tilt: 10, spin: .02 },
      { cls: 'mid', n: 9, size: 36, lag: .35, o: .75, tilt: 20, spin: .04 },
      { cls: 'near', n: 6, size: 60, lag: -.35, o: .95, tilt: 34, spin: .08 }
    ];
    depths.forEach(function (d, di) {
      var layer = sky.appendChild(el('div', 'layer ' + d.cls));
      var n = few ? (d.cls === 'near' ? 0 : Math.ceil(d.n / 2)) : d.n;
      for (var i = 0; i < n; i++) {
        // stratified: alternate sides, each token its own slice of height, jittered so none pile up
        var side = i % 2, slot = Math.floor(i / 2), slots = Math.ceil(n / 2);
        var band = d.cls === 'far' ? 24 : 13;
        var x = side ? 96 - band + rnd() * band - 4 : 2 + rnd() * band;
        var y = 4 + (slot + .15 + rnd() * .7) * (64 / slots);
        var hot = d.cls !== 'far' && rnd() < .25;
        var t = layer.appendChild(el('span', 'tok' + (hot ? ' hot' : ''), words[(i * 7 + di * 5 + 2) % words.length]));
        t.style.cssText = 'left:' + x.toFixed(1) + '%;top:' + y.toFixed(1) + '%;--s:' + d.size + 'px;opacity:' + d.o + ';' +
          'animation-duration:' + (5 + rnd() * 5).toFixed(1) + 's;animation-delay:' + (-rnd() * 10).toFixed(1) + 's;--r:' + Math.round(rnd() * 30 - 15) + 'deg';
        t.dataset.spin = ((rnd() < .5 ? -1 : 1) * d.spin * (.6 + rnd() * .8)).toFixed(3);
      }
      layers.push({ layer: layer, lag: d.lag, tilt: d.tilt, toks: Array.prototype.slice.call(layer.children) });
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
      if (ground) ground.style.transform = 'translate3d(' + (now.px * 8).toFixed(2) + 'px,' + (y * .55 + now.py * 5).toFixed(2) + 'px,0)';
      layers.forEach(function (L) {
        L.layer.style.transform = 'translate3d(' + (now.px * L.tilt).toFixed(2) + 'px,' + (y * L.lag + now.py * L.tilt * .6).toFixed(2) + 'px,0)';
        L.toks.forEach(function (t) { t.style.rotate = (y * t.dataset.spin).toFixed(2) + 'deg'; });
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
