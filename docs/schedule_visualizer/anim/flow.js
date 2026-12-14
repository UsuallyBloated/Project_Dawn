/* Project Dawn schedule: mana flow along dependency links.
   One canvas laid over the timeline (#tl), drawn above the SVG links. It animates
   motes travelling along "hot" dependency beziers, a comet that walks a chain of
   steps, and small spark bursts. Plain JS, no libraries; idle cost is zero (the
   animation loop runs only while something moves). */
(function () {
  'use strict';
  window.PD = window.PD || {};

  // ---- tuning -------------------------------------------------------------
  var MOTE_SPEED = 140;      // px per second along the curve
  var TAIL_SAMPLES = 8;      // samples in a mote's tail
  var TAIL_SPACING = 5;      // px between tail samples
  var MOTE_GLOW = 16;        // px, glow sprite size of a mote head
  var MOTE_CORE = 5;         // px, white-hot core
  var EDGE_FADE = 18;        // px, fade in/out at each end of a path
  var LUT_STEPS = 32;        // arc-length lookup resolution per path
  var HOP_MS = 320;          // walk: time per hop
  var MAX_PARTICLES = 500;
  var MAX_DPR = 2;
  var MAX_CANVAS_SIDE = 16000; // device px; browsers refuse larger canvases
  var MAX_CANVAS_AREA = 40e6;  // device px
  var FALLBACK = '#ffb38a';    // dawn

  // ---- module state -------------------------------------------------------
  var host = null, canvas = null, ctx = null, ro = null;
  var cssW = 0, cssH = 0, offX = 0, offY = 0;
  var paths = new Map();     // key -> path record (hot only)
  var particles = [];
  var rings = [];
  var walkState = null;
  var running = false, rafId = 0, lastT = 0;
  var dirty = null;          // rect drawn last frame, cleared next frame
  var warned = false, dead = false;
  var spriteCache = new Map();
  var rmQuery = null;

  function reduced() {
    try {
      if (!rmQuery && window.matchMedia) rmQuery = window.matchMedia('(prefers-reduced-motion: reduce)');
      return !!(rmQuery && rmQuery.matches);
    } catch (e) { return false; }
  }

  function fail(e) {
    dead = true;
    stop();
    clearAll();
    if (!warned) { warned = true; try { console.warn('[PD.flow] animation stopped:', e); } catch (_) {} }
  }

  // ---- colour sprites (pre-rendered glows, cached per colour) -------------
  function rgb(hex) {
    var h = String(hex || FALLBACK).trim();
    var m = /^#?([0-9a-f]{3}|[0-9a-f]{6})$/i.exec(h);
    if (!m) return rgb(FALLBACK);
    h = m[1];
    if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
    var n = parseInt(h, 16);
    return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
  }

  function makeSprite(stops) {
    var c = document.createElement('canvas');
    c.width = c.height = 64;
    var g = c.getContext('2d');
    var gr = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    for (var i = 0; i < stops.length; i++) gr.addColorStop(stops[i][0], stops[i][1]);
    g.fillStyle = gr;
    g.fillRect(0, 0, 64, 64);
    return c;
  }

  function glowSprite(color) {
    var key = 'g' + color;
    var s = spriteCache.get(key);
    if (s) return s;
    var c = rgb(color), r = c[0], gg = c[1], b = c[2];
    s = makeSprite([
      [0, 'rgba(' + Math.min(255, r + 80) + ',' + Math.min(255, gg + 80) + ',' + Math.min(255, b + 80) + ',1)'],
      [0.22, 'rgba(' + r + ',' + gg + ',' + b + ',0.75)'],
      [0.55, 'rgba(' + r + ',' + gg + ',' + b + ',0.18)'],
      [1, 'rgba(' + r + ',' + gg + ',' + b + ',0)']
    ]);
    spriteCache.set(key, s);
    return s;
  }

  function coreSprite() {
    var s = spriteCache.get('core');
    if (s) return s;
    s = makeSprite([[0, 'rgba(255,255,255,1)'], [0.45, 'rgba(255,250,240,0.55)'], [1, 'rgba(255,245,230,0)']]);
    spriteCache.set('core', s);
    return s;
  }

  // ---- drawing helpers (track the dirty rect) -----------------------------
  function mark(x, y, rad) {
    if (!dirty) dirty = { x0: x - rad, y0: y - rad, x1: x + rad, y1: y + rad };
    else {
      if (x - rad < dirty.x0) dirty.x0 = x - rad;
      if (y - rad < dirty.y0) dirty.y0 = y - rad;
      if (x + rad > dirty.x1) dirty.x1 = x + rad;
      if (y + rad > dirty.y1) dirty.y1 = y + rad;
    }
  }

  function blit(sprite, x, y, size, alpha) {
    if (alpha <= 0.01 || size <= 0.2) return;
    ctx.globalAlpha = alpha > 1 ? 1 : alpha;
    var h = size / 2;
    ctx.drawImage(sprite, x - h, y - h, size, size);
    mark(x, y, h);
  }

  function clearAll() {
    if (ctx && canvas) {
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      applyTransform();
    }
    dirty = null;
  }

  function applyTransform() {
    if (!ctx || !canvas || !cssW) return;
    var sx = canvas.width / cssW, sy = canvas.height / cssH;
    ctx.setTransform(sx, 0, 0, sy, -offX * sx, -offY * sy);
  }

  // ---- canvas sizing ------------------------------------------------------
  function resize() {
    if (!host || !canvas) return;
    cssW = Math.max(1, host.clientWidth);
    cssH = Math.max(1, host.clientHeight);
    // The caller's coordinates are measured from the border box; the canvas
    // starts at the padding box.
    offX = host.clientLeft || 0;
    offY = host.clientTop || 0;
    var dpr = Math.min(MAX_DPR, window.devicePixelRatio || 1);
    dpr = Math.min(dpr, MAX_CANVAS_SIDE / cssW, MAX_CANVAS_SIDE / cssH, Math.sqrt(MAX_CANVAS_AREA / (cssW * cssH)));
    if (!(dpr > 0)) dpr = 1;
    var w = Math.max(1, Math.round(cssW * dpr)), h = Math.max(1, Math.round(cssH * dpr));
    if (canvas.width !== w) canvas.width = w;
    if (canvas.height !== h) canvas.height = h;
    dirty = null;
    applyTransform();
    if (running) return;
    if (hasWork()) start();
  }

  // ---- bezier + arc length ------------------------------------------------
  function bez(p, t, out) {
    var u = 1 - t, uu = u * u, tt = t * t;
    var a = uu * u, b = 3 * uu * t, c = 3 * u * tt, d = tt * t;
    out.x = a * p[0] + b * p[2] + c * p[4] + d * p[6];
    out.y = a * p[1] + b * p[3] + c * p[5] + d * p[7];
    return out;
  }

  function buildLut(p) {
    var lut = new Float32Array(LUT_STEPS + 1);
    var prev = { x: p[0], y: p[1] }, cur = { x: 0, y: 0 }, acc = 0;
    for (var i = 1; i <= LUT_STEPS; i++) {
      bez(p, i / LUT_STEPS, cur);
      acc += Math.hypot(cur.x - prev.x, cur.y - prev.y);
      lut[i] = acc;
      prev.x = cur.x; prev.y = cur.y;
    }
    return lut;
  }

  var tmpPt = { x: 0, y: 0 };
  function atLength(rec, s) {
    var lut = rec.lut, len = rec.len;
    if (s <= 0) return bez(rec.p, 0, tmpPt);
    if (s >= len) return bez(rec.p, 1, tmpPt);
    var lo = 0, hi = LUT_STEPS;
    while (hi - lo > 1) { var mid = (lo + hi) >> 1; if (lut[mid] < s) lo = mid; else hi = mid; }
    var seg = lut[hi] - lut[lo];
    var f = seg > 0 ? (s - lut[lo]) / seg : 0;
    return bez(rec.p, (lo + f) / LUT_STEPS, tmpPt);
  }

  function pathKey(o) {
    var p = o.p, k = '';
    for (var i = 0; i < 8; i++) k += (+p[i]).toFixed(1) + ',';
    return k + String(o.color || '');
  }

  // ---- the loop -----------------------------------------------------------
  function hasWork() {
    return !dead && (paths.size > 0 || walkState || particles.length > 0 || rings.length > 0);
  }

  function start() {
    if (running || dead || !ctx) return;
    if (document.hidden) return; // visibilitychange restarts it
    running = true;
    lastT = 0;
    rafId = requestAnimationFrame(frame);
  }

  function stop() {
    running = false;
    if (rafId) { try { cancelAnimationFrame(rafId); } catch (_) {} }
    rafId = 0;
  }

  function onVisibility() {
    try {
      if (document.hidden) stop();
      else if (hasWork()) start();
    } catch (e) { fail(e); }
  }

  function frame(now) {
    try {
      rafId = 0;
      if (!running || !ctx) return;
      if (document.hidden) { running = false; return; }
      var dt = lastT ? (now - lastT) / 1000 : 1 / 60;
      lastT = now;
      if (dt > 0.05) dt = 0.05;
      if (dt < 0) dt = 0;

      // clear what was drawn last frame
      if (dirty) {
        ctx.clearRect(dirty.x0 - 2, dirty.y0 - 2, dirty.x1 - dirty.x0 + 4, dirty.y1 - dirty.y0 + 4);
        dirty = null;
      }
      ctx.globalCompositeOperation = 'lighter';

      stepPaths(dt);
      stepWalk(dt);
      stepRings(dt);
      stepParticles(dt);

      ctx.globalAlpha = 1;
      ctx.globalCompositeOperation = 'source-over';

      if (hasWork()) rafId = requestAnimationFrame(frame);
      else {
        running = false;
        if (dirty) { ctx.clearRect(dirty.x0 - 2, dirty.y0 - 2, dirty.x1 - dirty.x0 + 4, dirty.y1 - dirty.y0 + 4); dirty = null; }
      }
    } catch (e) { fail(e); }
  }

  // ---- motes on hot paths -------------------------------------------------
  function stepPaths(dt) {
    if (!paths.size) return;
    var core = coreSprite();
    paths.forEach(function (rec) {
      var len = rec.len;
      if (len < 2) return;
      var glow = rec.sprite;
      rec.phase = (rec.phase + MOTE_SPEED * dt) % len;
      var n = rec.n, gap = len / n;
      for (var m = 0; m < n; m++) {
        var s = (rec.phase + m * gap) % len;
        // tail (drawn first so the head sits on top)
        for (var k = TAIL_SAMPLES; k >= 1; k--) {
          var ts = s - k * TAIL_SPACING;
          if (ts < 0) continue;
          var ef = Math.min(1, ts / EDGE_FADE, (len - ts) / EDGE_FADE);
          var f = 1 - k / (TAIL_SAMPLES + 1);
          var pt = atLength(rec, ts);
          blit(glow, pt.x, pt.y, MOTE_GLOW * (0.35 + 0.5 * f), 0.55 * f * f * ef);
        }
        var e = Math.min(1, s / EDGE_FADE, (len - s) / EDGE_FADE);
        var h = atLength(rec, s);
        var hx = h.x, hy = h.y;
        blit(glow, hx, hy, MOTE_GLOW, 0.95 * e);
        blit(core, hx, hy, MOTE_CORE, e);
      }
    });
  }

  // ---- particles and rings ------------------------------------------------
  function spawn(x, y, vx, vy, life, size, color, grav) {
    if (particles.length >= MAX_PARTICLES) particles.shift();
    particles.push({ x: x, y: y, vx: vx, vy: vy, life: life, max: life, size: size, sprite: glowSprite(color), grav: grav || 0 });
  }

  function stepParticles(dt) {
    if (!particles.length) return;
    var core = coreSprite();
    var keep = 0;
    for (var i = 0; i < particles.length; i++) {
      var q = particles[i];
      q.life -= dt;
      if (q.life <= 0) continue;
      var drag = Math.pow(0.08, dt);
      q.vx *= drag; q.vy = q.vy * drag + q.grav * dt;
      q.x += q.vx * dt; q.y += q.vy * dt;
      var a = q.life / q.max;
      blit(q.sprite, q.x, q.y, q.size * (0.5 + 0.5 * a), a);
      if (a > 0.5) blit(core, q.x, q.y, q.size * 0.3, (a - 0.5) * 1.6);
      particles[keep++] = q;
    }
    particles.length = keep;
  }

  function ring(x, y, color, r1, dur) {
    rings.push({ x: x, y: y, color: color, t: 0, dur: dur, r1: r1 });
  }

  function stepRings(dt) {
    if (!rings.length) return;
    var keep = 0;
    for (var i = 0; i < rings.length; i++) {
      var g = rings[i];
      g.t += dt;
      if (g.t >= g.dur) continue;
      var f = g.t / g.dur, ease = 1 - Math.pow(1 - f, 3);
      var r = 4 + (g.r1 - 4) * ease;
      ctx.globalAlpha = 0.85 * (1 - f);
      ctx.strokeStyle = g.color;
      ctx.lineWidth = 2.2 * (1 - f) + 0.6;
      ctx.beginPath();
      ctx.arc(g.x, g.y, r, 0, Math.PI * 2);
      ctx.stroke();
      mark(g.x, g.y, r + 3);
      rings[keep++] = g;
    }
    rings.length = keep;
  }

  function burstAt(x, y, color, count, speed, life) {
    for (var i = 0; i < count; i++) {
      var a = (i / count) * Math.PI * 2 + Math.random() * 0.4;
      var v = speed * (0.45 + Math.random() * 0.7);
      spawn(x, y, Math.cos(a) * v, Math.sin(a) * v - speed * 0.15, life * (0.7 + Math.random() * 0.4),
        6 + Math.random() * 6, Math.random() < 0.25 ? '#ffffff' : color, 60);
    }
  }

  // ---- the walking comet --------------------------------------------------
  function easeInOut(t) { return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2; }

  function safeStep(w, i) {
    if (!w.onStep) return;
    try { w.onStep(w.pts[i].id, i); } catch (e) { try { console.warn('[PD.flow] walk onStep threw:', e); } catch (_) {} }
  }

  function stepWalk(dt) {
    var w = walkState;
    if (!w) return;
    w.elapsed += dt * 1000;
    var n = w.pts.length;
    var target = Math.min(n - 1, Math.floor(w.elapsed / HOP_MS));
    while (w.reached < target) {
      w.reached++;
      var pp = w.pts[w.reached];
      if (w.reached === n - 1) {
        ring(pp.x, pp.y, pp.color, 42, 0.75);
        burstAt(pp.x, pp.y, pp.color, 32, 150, 0.75);
      } else {
        ring(pp.x, pp.y, pp.color, 22, 0.45);
      }
      safeStep(w, w.reached);
      if (walkState !== w) return; // cancelled from inside onStep
    }
    if (w.reached >= n - 1) { walkState = null; return; }

    // position on the current hop: a gentle arc curving upward
    var a = w.pts[w.reached], b = w.pts[w.reached + 1];
    var t = easeInOut((w.elapsed - w.reached * HOP_MS) / HOP_MS);
    var dx = b.x - a.x, dy = b.y - a.y, dist = Math.hypot(dx, dy);
    var lift = Math.min(70, 10 + dist * 0.25);
    var cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2 - lift;
    var u = 1 - t;
    var x = u * u * a.x + 2 * u * t * cx + t * t * b.x;
    var y = u * u * a.y + 2 * u * t * cy + t * t * b.y;
    var color = b.color || FALLBACK;

    w.trail.push(x, y);
    if (w.trail.length > 28) w.trail.splice(0, 2);
    var glow = glowSprite(color), core = coreSprite();
    var cnt = w.trail.length / 2;
    for (var i = 0; i < cnt - 1; i++) {
      var f = (i + 1) / cnt;
      blit(glow, w.trail[i * 2], w.trail[i * 2 + 1], 22 * f, 0.6 * f * f);
    }
    blit(glow, x, y, 30, 1);
    blit(core, x, y, 9, 1);

    // sparkles shed along the way
    w.spark += dt * 60;
    while (w.spark >= 1) {
      w.spark -= 1;
      spawn(x + (Math.random() - 0.5) * 4, y + (Math.random() - 0.5) * 4,
        (Math.random() - 0.5) * 40, (Math.random() - 0.5) * 40 - 10,
        0.35 + Math.random() * 0.3, 4 + Math.random() * 4,
        Math.random() < 0.3 ? '#ffffff' : color, 40);
    }
  }

  // ---- public API ---------------------------------------------------------
  function mount(tlEl) {
    try {
      if (canvas) destroy();
      if (!tlEl) return;
      host = tlEl;
      canvas = document.createElement('canvas');
      canvas.setAttribute('aria-hidden', 'true');
      canvas.style.cssText = 'position:absolute;inset:0;left:0;top:0;width:100%;height:100%;pointer-events:none;z-index:1;display:block';
      host.appendChild(canvas);
      ctx = canvas.getContext('2d');
      if (!ctx) { fail(new Error('no 2d context')); return; }
      dead = false;
      resize();
      if (window.ResizeObserver) {
        ro = new ResizeObserver(function () { try { resize(); } catch (e) { fail(e); } });
        ro.observe(host);
      } else {
        window.addEventListener('resize', resize);
      }
      document.addEventListener('visibilitychange', onVisibility);
    } catch (e) { fail(e); }
  }

  function set(list) {
    try {
      if (dead || !ctx) return;
      if (reduced()) { if (paths.size) { paths.clear(); if (!hasWork()) { stop(); clearAll(); } } return; }
      var next = new Map();
      if (list && list.length) {
        for (var i = 0; i < list.length; i++) {
          var o = list[i];
          if (!o || !o.hot || !o.p || o.p.length < 8) continue;
          var ok = true;
          for (var j = 0; j < 8; j++) if (!isFinite(o.p[j])) { ok = false; break; }
          if (!ok) continue;
          var key = pathKey(o);
          if (next.has(key)) continue;
          var rec = paths.get(key);
          if (!rec) {
            var p = [];
            for (var q = 0; q < 8; q++) p.push(+o.p[q]);
            var lut = buildLut(p), len = lut[LUT_STEPS];
            rec = {
              p: p, lut: lut, len: len,
              n: len < 180 ? 2 : 3,
              phase: Math.random() * len,
              sprite: glowSprite(o.color || FALLBACK)
            };
          }
          next.set(key, rec);
        }
      }
      paths = next;
      if (hasWork()) start();
      else if (!running) clearAll();
    } catch (e) { fail(e); }
  }

  function walk(points, onStep) {
    var cancelled = false;
    var cancel = function () {
      cancelled = true;
      if (walkState && walkState.token === cancel) walkState = null;
    };
    try {
      if (walkState) walkState = null; // a new walk cancels the previous one
      var pts = [];
      if (points) for (var i = 0; i < points.length; i++) {
        var pt = points[i];
        if (pt && isFinite(pt.x) && isFinite(pt.y)) pts.push({ x: +pt.x, y: +pt.y, id: pt.id, color: pt.color || FALLBACK });
      }
      if (!pts.length) return cancel;

      if (dead || !ctx || reduced()) {
        setTimeout(function () {
          for (var k = 0; k < pts.length && !cancelled; k++) {
            try { if (onStep) onStep(pts[k].id, k); } catch (e) { try { console.warn('[PD.flow] walk onStep threw:', e); } catch (_) {} }
          }
        }, 0);
        return cancel;
      }

      var w = { pts: pts, onStep: onStep, reached: 0, elapsed: 0, trail: [], spark: 0, token: cancel };
      walkState = w;
      var p0 = pts[0];
      if (pts.length === 1) {
        ring(p0.x, p0.y, p0.color, 42, 0.75);
        burstAt(p0.x, p0.y, p0.color, 32, 150, 0.75);
        walkState = null;
      } else {
        ring(p0.x, p0.y, p0.color, 22, 0.45);
      }
      safeStep(w, 0);
      start();
    } catch (e) { fail(e); }
    return cancel;
  }

  function burst(x, y, color) {
    try {
      if (dead || !ctx || reduced()) return;
      if (!isFinite(x) || !isFinite(y)) return;
      color = color || FALLBACK;
      for (var i = 0; i < 16; i++) {
        var a = (i / 16) * Math.PI * 2 + Math.random() * 0.35;
        var v = 70 + Math.random() * 70;
        spawn(+x, +y, Math.cos(a) * v, Math.sin(a) * v - 15, 0.35 + Math.random() * 0.15,
          5 + Math.random() * 5, Math.random() < 0.25 ? '#ffffff' : color, 50);
      }
      start();
    } catch (e) { fail(e); }
  }

  function destroy() {
    try {
      stop();
      if (ro) { try { ro.disconnect(); } catch (_) {} ro = null; }
      window.removeEventListener('resize', resize);
      document.removeEventListener('visibilitychange', onVisibility);
      if (canvas && canvas.parentNode) canvas.parentNode.removeChild(canvas);
    } catch (e) {
      if (!warned) { warned = true; try { console.warn('[PD.flow] destroy failed:', e); } catch (_) {} }
    }
    canvas = null; ctx = null; host = null;
    paths = new Map(); particles = []; rings = []; walkState = null; dirty = null;
  }

  window.PD.flow = { mount: mount, set: set, walk: walk, burst: burst, destroy: destroy };
})();
