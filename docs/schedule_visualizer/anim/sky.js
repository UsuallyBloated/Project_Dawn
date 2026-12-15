/* sky.js: the hero's scene for "The road to the door", drawn as a clock of the plan.
   A canvas behind the hero text: stars, a faint crescent, three ridges, a winding road to a
   door on the right hill, and a gnome standing on the road at today's place in the plan.
   The sun's height and the sky's warmth follow the same progress: a glow under the ridge at
   the plan's start, fully risen with rays at the door. Lantern posts mark points on the road.
   Usage: PD.sky.mount(el, { progress, lanterns, doorOpen, snow, seed, doorLabel })
   Each lantern is { at, lit, label, sub }; a lamp and the door show their label and sub
   on hover, focus or tap.
     returns { destroy(), setRunning(bool) }.
   The gnome is drawn by PD.gnome.draw(ctx, x, footY, heightPx, clip, t, facing) once
   PD.gnome.ready resolves; while it is absent or declines, a silhouette stands in.
   Static layers are pre-rendered on resize; each frame only draws what moves. */
(function () {
  'use strict';

  var PD = (window.PD = window.PD || {});

  var RUN_T = 8;       // seconds to run from the mount's place to the door
  var STEP = 3;        // ridge profile sample spacing, CSS px
  var TAU = Math.PI * 2;

  // Road control points as fractions of width and height; the last one is the door's sill.
  var ROAD = [
    [-0.03, 1.06], [0.10, 0.96], [0.24, 0.925], [0.36, 0.965], [0.50, 0.905],
    [0.60, 0.865], [0.68, 0.89], [0.76, 0.835], [0.82, 0.785], [0.865, 0.745]
  ];
  var DOOR_X = 0.865;
  var HILL_X = 0.885;
  var ROAD_START_X = 0.10; // progress 0 stands here (the road before it is off the bottom edge)

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function lerp(a, b, t) { return a + (b - a) * t; }
  function smooth(t) { return t * t * (3 - 2 * t); }
  function sstep(a, b, x) { return smooth(clamp((x - a) / (b - a), 0, 1)); }

  function mulberry32(a) {
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function makeNoise(rnd) {
    var v = [];
    for (var i = 0; i < 256; i++) v.push(rnd());
    return function (x) {
      var i = Math.floor(x), f = x - i;
      return lerp(v[i & 255], v[(i + 1) & 255], smooth(f));
    };
  }
  // Sharp-crested mountain noise in [0,1].
  function ridged(noise, x) {
    var s = 0, amp = 0.55, fr = 1, norm = 0;
    for (var o = 0; o < 4; o++) {
      var r = 1 - Math.abs(2 * noise(x * fr + o * 31.7) - 1);
      s += r * r * amp; norm += amp; amp *= 0.5; fr *= 2.1;
    }
    return s / norm;
  }
  function fbm(noise, x) {
    var s = 0, amp = 0.5, fr = 1, norm = 0;
    for (var o = 0; o < 3; o++) {
      s += noise(x * fr + o * 17.3) * amp; norm += amp; amp *= 0.5; fr *= 2.2;
    }
    return s / norm;
  }

  function canvasOf(w, h) {
    var c = document.createElement('canvas');
    c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h));
    return c;
  }
  function radialSprite(px, stops) {
    var c = canvasOf(px, px), g = c.getContext('2d');
    var gr = g.createRadialGradient(px / 2, px / 2, 0, px / 2, px / 2, px / 2);
    for (var i = 0; i < stops.length; i++) gr.addColorStop(stops[i][0], stops[i][1]);
    g.fillStyle = gr; g.fillRect(0, 0, px, px);
    return c;
  }
  function raySprite(px, rnd, n, inner, mid) {
    var c = canvasOf(px, px), g = c.getContext('2d'), r = px / 2;
    g.translate(r, r);
    var gr = g.createRadialGradient(0, 0, 0, 0, 0, r);
    gr.addColorStop(0, inner);
    gr.addColorStop(0.3, mid);
    gr.addColorStop(1, 'rgba(255,138,107,0)');
    g.fillStyle = gr;
    g.beginPath();
    for (var i = 0; i < n; i++) {
      var a = (i / n) * TAU + rnd() * 0.15, w = 0.03 + rnd() * 0.05;
      g.moveTo(0, 0);
      g.arc(0, 0, r * (0.65 + 0.35 * rnd()), a - w, a + w);
      g.closePath();
    }
    g.fill();
    return c;
  }

  function archPath(g, cx, base, w, h) {
    var r = w / 2;
    g.beginPath();
    g.moveTo(cx - r, base);
    g.lineTo(cx - r, base - h + r);
    g.arc(cx, base - h + r, r, Math.PI, 0);
    g.lineTo(cx + r, base);
    g.closePath();
  }

  function pinePath(g, x, base, h) {
    var w = h * 0.42;
    g.moveTo(x, base - h);
    g.lineTo(x + w * 0.5, base - h * 0.55);
    g.lineTo(x + w * 0.3, base - h * 0.55);
    g.lineTo(x + w * 0.75, base - h * 0.12);
    g.lineTo(x + w * 0.12, base - h * 0.12);
    g.lineTo(x + w * 0.12, base + h * 0.08);
    g.lineTo(x - w * 0.12, base + h * 0.08);
    g.lineTo(x - w * 0.12, base - h * 0.12);
    g.lineTo(x - w * 0.75, base - h * 0.12);
    g.lineTo(x - w * 0.3, base - h * 0.55);
    g.lineTo(x - w * 0.5, base - h * 0.55);
    g.closePath();
  }

  // The fallback traveller, in unit space: feet at (0,0), facing +x, about 1.18 tall.
  // A pose: a (leg spread), liftL/liftR (foot lifts), legBob (hips), bob (upper body),
  // handDx (arm swing), sw (cloak sway), swing (lantern).
  function walkPose(ph, stride, lift, bobAmp, t) {
    var bob = -Math.abs(Math.sin(ph)) * bobAmp;
    return {
      a: Math.sin(ph) * stride, liftL: Math.max(0, -Math.cos(ph)) * lift, liftR: Math.max(0, Math.cos(ph)) * lift,
      legBob: bob, bob: bob, handDx: Math.sin(ph) * 0.02 * (stride / 0.5), sw: Math.sin(ph * 2) * 0.012 * (stride / 0.5),
      swing: Math.sin(t * 3.1) * 0.2 + Math.sin(ph) * 0.25 * (stride / 0.5)
    };
  }
  function idlePose(t) {
    // Feet planted, a slow breath lifting the body a hair, the lantern barely swaying.
    var breath = (0.5 + 0.5 * Math.sin(t * 1.7)) * 0.014;
    return { a: 0.09, liftL: 0, liftR: 0, legBob: 0, bob: -breath, handDx: 0, sw: Math.sin(t * 0.9) * 0.006,
      swing: Math.sin(t * 1.3) * 0.08 };
  }
  function handPos(p) { return [0.21 + p.handDx, -0.45 + p.bob]; }
  function gnomeLeg(c, hx, legBob, a, lift) {
    var hy = -0.28 + legBob;
    var fx = hx + Math.sin(a) * 0.26, fy = hy + Math.cos(a) * 0.26 - lift;
    c.lineWidth = 0.085;
    c.beginPath(); c.moveTo(hx, hy); c.lineTo(fx, fy); c.stroke();
    c.lineWidth = 0.07;
    c.beginPath(); c.moveTo(fx - 0.01, fy - 0.012); c.lineTo(fx + 0.06, fy - 0.012); c.stroke();
  }
  function gnomeShape(c, p, col) {
    var bob = p.bob;
    c.fillStyle = c.strokeStyle = col;
    c.lineCap = 'round'; c.lineJoin = 'round';
    gnomeLeg(c, -0.035, p.legBob, -p.a, p.liftL);
    gnomeLeg(c, 0.035, p.legBob, p.a, p.liftR);
    // cloak
    var sw = p.sw;
    c.beginPath();
    c.moveTo(-0.08, -0.63 + bob);
    c.quadraticCurveTo(-0.17 + sw, -0.45 + bob, -0.23 + sw, -0.25 + p.legBob);
    c.quadraticCurveTo(-0.02, -0.2 + p.legBob, 0.16, -0.26 + p.legBob);
    c.quadraticCurveTo(0.14, -0.47 + bob, 0.08, -0.63 + bob);
    c.closePath(); c.fill();
    // head and nose
    c.beginPath(); c.arc(0.02, -0.7 + bob, 0.105, 0, TAU); c.fill();
    c.beginPath(); c.arc(0.125, -0.69 + bob, 0.034, 0, TAU); c.fill();
    // beard
    c.beginPath();
    c.moveTo(-0.03, -0.69 + bob);
    c.quadraticCurveTo(0.14, -0.67 + bob, 0.12, -0.6 + bob);
    c.quadraticCurveTo(0.08, -0.5 + bob, 0.03, -0.46 + bob);
    c.quadraticCurveTo(0.0, -0.56 + bob, -0.03, -0.69 + bob);
    c.fill();
    // tall hat leaning back
    var tipX = -0.25 - sw * 1.2, tipY = -1.17 + bob;
    c.beginPath();
    c.moveTo(-0.16, -0.74 + bob);
    c.quadraticCurveTo(-0.08, -0.93 + bob, tipX, tipY);
    c.quadraticCurveTo(0.06, -0.95 + bob, 0.18, -0.75 + bob);
    c.quadraticCurveTo(0.01, -0.71 + bob, -0.16, -0.74 + bob);
    c.fill();
    // arm, string and lantern frame
    var hand = handPos(p);
    c.lineWidth = 0.06;
    c.beginPath(); c.moveTo(0.05, -0.58 + bob); c.quadraticCurveTo(0.13, -0.56 + bob, hand[0], hand[1]); c.stroke();
    var lx = hand[0] + Math.sin(p.swing) * 0.09, ly = hand[1] + Math.cos(p.swing) * 0.09;
    c.lineWidth = 0.018;
    c.beginPath(); c.moveTo(hand[0], hand[1]); c.lineTo(lx, ly); c.stroke();
    c.fillRect(lx - 0.03, ly, 0.06, 0.08);
  }

  function noopApi() { return { destroy: function () {}, setRunning: function () {} }; }

  function mount(el, opts) {
    try {
      return mountInner(el, opts || {});
    } catch (e) {
      try { console.warn('PD.sky: mount failed', e); } catch (_) {}
      return noopApi();
    }
  }

  function mountInner(el, opts) {
    if (!el || !el.appendChild) return noopApi();
    var seed = typeof opts.seed === 'number' ? opts.seed | 0 : 20261212;
    var progress = clamp(Number(opts.progress) || 0, 0, 1);
    var doorOpen = !!opts.doorOpen;
    var snowOn = !!opts.snow;
    var lanternSpec = [];
    if (opts.lanterns && opts.lanterns.length) {
      for (var li = 0; li < opts.lanterns.length; li++) {
        var lo = opts.lanterns[li];
        if (!lo || !isFinite(Number(lo.at))) continue;
        lanternSpec.push({ at: clamp(Number(lo.at), 0, 1), lit: !!lo.lit, label: String(lo.label || ''), sub: String(lo.sub || '') });
      }
    }

    var madeRelative = false;
    if (window.getComputedStyle(el).position === 'static') { el.style.position = 'relative'; madeRelative = true; }

    var canvas = document.createElement('canvas');
    canvas.setAttribute('aria-hidden', 'true');
    canvas.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;z-index:0;pointer-events:none;display:block';
    el.insertBefore(canvas, el.firstChild);
    var ctx = canvas.getContext('2d');

    // The labels: a hit area over each lamp and the door, and one tip shown for whichever
    // is hovered, focused or tapped. The canvas takes no pointer; only these small areas do.
    var tipLayer = document.createElement('div');
    tipLayer.style.cssText = 'position:absolute;inset:0;z-index:2;pointer-events:none';
    var tip = document.createElement('div');
    tip.setAttribute('role', 'tooltip');
    tip.style.cssText = 'position:absolute;display:none;max-width:240px;padding:7px 10px;border-radius:8px;' +
      'background:rgba(8,18,17,0.94);border:1px solid rgba(255,179,138,0.45);color:#e9efe9;font:13px/1.35 system-ui,sans-serif;' +
      'box-shadow:0 4px 18px rgba(0,0,0,0.5);transform:translate(-50%,calc(-100% - 10px));white-space:normal;pointer-events:none';
    tipLayer.appendChild(tip);
    el.appendChild(tipLayer);
    var spots = [], tipFor = null;
    function showTip(sp) {
      tipFor = sp;
      tip.textContent = '';
      var b = document.createElement('b'); b.textContent = sp.label; b.style.cssText = 'display:block;color:#ffb38a;font-weight:600';
      tip.appendChild(b);
      if (sp.sub) { var d = document.createElement('span'); d.textContent = sp.sub; d.style.cssText = 'display:block;color:#a3b5b0'; tip.appendChild(d); }
      tip.style.display = 'block';
      var tx = clamp(sp.cx, 130, Math.max(130, W - 130));
      tip.style.left = tx + 'px'; tip.style.top = sp.top + 'px';
    }
    function hideTip(sp) { if (!sp || tipFor === sp) { tipFor = null; tip.style.display = 'none'; } }
    function makeSpot(label, sub) {
      var b = document.createElement('button');
      b.type = 'button';
      b.setAttribute('aria-label', sub ? label + ', ' + sub : label);
      b.style.cssText = 'position:absolute;pointer-events:auto;background:transparent;border:0;padding:0;margin:0;cursor:help;border-radius:6px';
      var sp = { el: b, label: label, sub: sub, cx: 0, top: 0 };
      b.addEventListener('mouseenter', function () { showTip(sp); });
      b.addEventListener('mouseleave', function () { hideTip(sp); });
      b.addEventListener('focus', function () { showTip(sp); });
      b.addEventListener('blur', function () { hideTip(sp); });
      b.addEventListener('click', function (e) { e.stopPropagation(); if (tipFor === sp) hideTip(sp); else showTip(sp); });
      tipLayer.appendChild(b);
      spots.push(sp);
      return sp;
    }
    function onDocTap() { hideTip(null); }
    document.addEventListener('click', onDocTap);
    function placeSpot(sp, x0, y0, x1, y1) {
      var minW = 28, cx = (x0 + x1) / 2;
      var w = Math.max(minW, x1 - x0), h = Math.max(minW, y1 - y0);
      sp.el.style.left = (cx - w / 2) + 'px'; sp.el.style.top = (y1 - h) + 'px';
      sp.el.style.width = w + 'px'; sp.el.style.height = h + 'px';
      sp.cx = cx; sp.top = y1 - h;
      if (tipFor === sp) showTip(sp);
    }
    var lampSpots = lanternSpec.map(function (l) { return makeSpot(l.label, l.sub); });
    var doorSpot = opts.doorLabel && opts.doorLabel.label ? makeSpot(String(opts.doorLabel.label), String(opts.doorLabel.sub || '')) : null;
    function placeSpots() {
      for (var i = 0; i < lampSpots.length && i < lamps.length; i++) {
        var L = lamps[i];
        placeSpot(lampSpots[i], L.fx - L.h * 0.15, L.fy - L.h * 1.05, L.fx + L.h * 0.45, L.fy + 2);
      }
      if (doorSpot) placeSpot(doorSpot, door.x - door.w, door.base - door.h * 1.2, door.x + door.w, door.base + 2);
    }
    if (!ctx) { canvas.remove(); return noopApi(); }

    var reduced = !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
    var finePointer = !!(window.matchMedia && window.matchMedia('(hover: hover) and (pointer: fine)').matches);

    // Size-independent sprites, made once.
    var spriteRnd = mulberry32(seed ^ 0x51ab);
    var warmGlow = radialSprite(256, [[0, 'rgba(255,222,184,1)'], [0.22, 'rgba(255,179,138,0.5)'], [0.55, 'rgba(255,138,107,0.14)'], [1, 'rgba(255,138,107,0)']]);
    var sunGlow = radialSprite(256, [[0, 'rgba(255,236,214,1)'], [0.12, 'rgba(255,200,160,0.6)'], [0.4, 'rgba(255,150,115,0.18)'], [1, 'rgba(255,138,107,0)']]);
    var coolGlow = radialSprite(64, [[0, 'rgba(233,239,233,0.6)'], [1, 'rgba(233,239,233,0)']]);
    var moteGlow = radialSprite(64, [[0, 'rgba(255,236,190,1)'], [0.25, 'rgba(255,190,120,0.55)'], [1, 'rgba(210,142,5,0)']]);
    var lampGlow = radialSprite(128, [[0, 'rgba(255,230,180,1)'], [0.18, 'rgba(255,190,120,0.55)'], [0.5, 'rgba(255,150,90,0.16)'], [1, 'rgba(255,138,80,0)']]);
    var flakeSprite = radialSprite(32, [[0, 'rgba(240,246,248,1)'], [0.45, 'rgba(240,246,248,0.75)'], [1, 'rgba(240,246,248,0)']]);
    var rays = raySprite(512, spriteRnd, 16, 'rgba(255,214,170,0.55)', 'rgba(255,179,138,0.2)');
    var doorRays = raySprite(512, spriteRnd, 22, 'rgba(255,240,205,0.75)', 'rgba(255,205,140,0.3)');

    var W = 0, H = 0, dpr = 1, u = 1, M = 16, ready = false;
    var skyCold = null, skyWarm = null, moon = null, layers = [], stars = [], motes = [], flakes = [], doorMotes = [];
    var sunX = 0, sunRidgeY = 0, sunR = 12;
    var moonX = 0, moonY = 0, moonR = 8;
    var road = null; // { x, y, sc, s, n, s0, s1, effLen }
    var door = { x: 0, base: 0, w: 12, h: 20 };
    var lamps = [];   // [{ x, y (glass centre), fx, fy (post foot), sc, lit, ph }]

    // Where on the road a plan fraction stands: a fraction of the walking distance (length
    // over perspective scale) between the first visible point and just short of the sill.
    function roadAt(f) {
      var s = lerp(road.s0, road.s1, clamp(f, 0, 1));
      var S = road.s, lo = 0, hi = road.n - 1;
      if (s <= S[0]) return [road.x[0], road.y[0], road.sc[0], 0, 0];
      if (s >= S[hi]) return [road.x[hi], road.y[hi], road.sc[hi], hi, 0];
      while (hi - lo > 1) { var m = (lo + hi) >> 1; if (S[m] <= s) lo = m; else hi = m; }
      var t = (s - S[lo]) / ((S[hi] - S[lo]) || 1);
      return [lerp(road.x[lo], road.x[hi], t), lerp(road.y[lo], road.y[hi], t), lerp(road.sc[lo], road.sc[hi], t), lo, t];
    }

    function build() {
      W = el.clientWidth; H = el.clientHeight;
      ready = false;
      if (W < 4 || H < 4) return;
      dpr = Math.min(2, window.devicePixelRatio || 1);
      canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
      u = clamp(Math.min(H / 300, W / 560), 0.55, 1.6);
      M = Math.ceil(16 * u);

      var rnd = mulberry32(seed);
      var noise = makeNoise(rnd);
      var n = Math.ceil((W + 2 * M) / STEP) + 1;
      var xs = new Array(n), far = new Array(n), mid = new Array(n), front = new Array(n);
      for (var i = 0; i < n; i++) {
        var x = -M + i * STEP, xf = x / W;
        xs[i] = x;
        far[i] = H * (0.66 - 0.09 * xf) - H * 0.13 * (0.35 + 0.65 * xf) * ridged(noise, xf * 3.2 + 5);
        far[i] = Math.max(far[i], H * 0.4);
        mid[i] = H * (0.74 - 0.07 * xf) - H * 0.09 * (0.35 + 0.65 * xf) * ridged(noise, xf * 5 + 41);
        var hill = Math.exp(-Math.pow((xf - HILL_X) / 0.12, 2));
        front[i] = H * (0.83 - 0.02 * xf) - H * 0.22 * hill - H * 0.025 * fbm(noise, xf * 7 + 77);
      }
      function colAt(x) { return clamp(Math.round((x + M) / STEP), 0, n - 1); }

      // The sun rises in the lowest notch of the far ridge on the right.
      var best = -1;
      for (i = 0; i < n; i++) {
        if (xs[i] >= W * 0.64 && xs[i] <= W * 0.8 && (best < 0 || far[i] > far[best])) best = i;
      }
      if (best < 0) best = colAt(W * 0.72);
      sunX = xs[best]; sunRidgeY = far[best];
      sunR = 13 * u;

      // Road: Catmull-Rom through the control points, sampled densely.
      var pts = ROAD.map(function (p) { return [p[0] * W, p[1] * H]; });
      var rx = [], ry = [];
      for (var s = 0; s < pts.length - 1; s++) {
        var p0 = pts[Math.max(0, s - 1)], p1 = pts[s], p2 = pts[s + 1], p3 = pts[Math.min(pts.length - 1, s + 2)];
        for (var k = 0; k < 28; k++) {
          var t = k / 28, t2 = t * t, t3 = t2 * t;
          rx.push(0.5 * (2 * p1[0] + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3));
          ry.push(0.5 * (2 * p1[1] + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3));
        }
      }
      rx.push(pts[pts.length - 1][0]); ry.push(pts[pts.length - 1][1]);
      var rn = rx.length, len = [0];
      for (k = 1; k < rn; k++) len.push(len[k - 1] + Math.hypot(rx[k] - rx[k - 1], ry[k] - ry[k - 1]));
      var L = len[rn - 1] || 1, sc = [], eff = [0];
      for (k = 0; k < rn; k++) sc.push(1 - 0.45 * Math.pow(len[k] / L, 0.9));
      // Walking distance: screen length over scale, so far stretches count as far as they are.
      for (k = 1; k < rn; k++) eff.push(eff[k - 1] + (len[k] - len[k - 1]) / (0.5 * (sc[k] + sc[k - 1])));

      door.x = DOOR_X * W; door.base = ROAD[ROAD.length - 1][1] * H;
      door.w = 13 * u; door.h = 21 * u;

      var k0 = 0, k1 = rn - 1;
      while (k0 < rn - 1 && rx[k0] < ROAD_START_X * W) k0++;
      while (k1 > k0 + 1 && rx[k1] > door.x - door.w * (doorOpen ? 0.15 : 1.05)) k1--;
      road = { x: rx, y: ry, sc: sc, s: eff, n: rn, s0: eff[k0], s1: eff[k1] };

      // Keep the front ground above the road and the door, with soft shoulders.
      for (k = 0; k < rn; k++) {
        var target = ry[k] - 9 * u * sc[k];
        var c0 = colAt(rx[k] - 40 * u), c1 = colAt(rx[k] + 40 * u);
        for (i = c0; i <= c1; i++) {
          var dx = xs[i] - rx[k];
          front[i] = Math.min(front[i], target + (dx * dx) / (10 * u));
        }
      }
      var dTarget = door.base - door.h - 7 * u, half = door.w / 2 + 5 * u;
      for (i = colAt(door.x - 60 * u); i <= colAt(door.x + 60 * u); i++) {
        var ex = Math.max(0, Math.abs(xs[i] - door.x) - half);
        front[i] = Math.min(front[i], dTarget + (ex * ex) / (14 * u));
      }

      // Lantern posts: on the far shoulder of the road, the lantern on an arm over it.
      lamps = [];
      for (k = 0; k < lanternSpec.length; k++) {
        var rp = roadAt(lanternSpec[k].at), q = rp[3];
        var a0 = Math.max(0, q - 2), a1 = Math.min(rn - 1, q + 2);
        var tx = rx[a1] - rx[a0], ty = ry[a1] - ry[a0], tl = Math.hypot(tx, ty) || 1;
        var nx = ty / tl, ny = -tx / tl; // the normal pointing up the screen (away)
        if (ny > 0) { nx = -nx; ny = -ny; }
        var off = 5.5 * u * rp[2];
        var footX = rp[0] + nx * off, footY = rp[1] + ny * off;
        var ph = 32 * u * rp[2];
        lamps.push({ fx: footX, fy: footY, h: ph, sc: rp[2], lit: lanternSpec[k].lit,
          x: footX + ph * 0.26, y: footY - ph * 0.74, ph: rnd() * TAU, label: lanternSpec[k].label });
      }

      // Pines: a scatter on the middle ridge, a few on the front ground away from the door.
      var midPines = [], frontPines = [];
      for (k = 0; k < 12; k++) {
        var px = W * (0.04 + 0.92 * rnd());
        midPines.push([px, mid[colAt(px)] + 1.5 * u, (5 + 6 * rnd()) * u]);
      }
      for (k = 0; k < 9; k++) {
        var fx = W * (0.3 + 0.48 * rnd());
        if (Math.abs(fx - door.x) < W * 0.06) continue;
        frontPines.push([fx, front[colAt(fx)] + 2 * u, (8 + 9 * rnd()) * u]);
      }

      // Sky: a cold night field and a warm dawn field, blended by progress each frame.
      var sd = Math.min(dpr, 1);
      skyCold = canvasOf(W * sd, H * sd);
      var g = skyCold.getContext('2d');
      g.scale(sd, sd);
      var gv = g.createLinearGradient(0, 0, 0, H * 0.7);
      gv.addColorStop(0, '#050d0c');
      gv.addColorStop(0.45, '#0b1716');
      gv.addColorStop(0.8, '#14292a');
      gv.addColorStop(1, '#233436');
      g.fillStyle = gv; g.fillRect(0, 0, W, H);

      skyWarm = canvasOf(W * sd, H * sd);
      g = skyWarm.getContext('2d');
      g.scale(sd, sd);
      // A lift of the whole upper sky toward a dusky blue, then the dawn bloom over the notch.
      var gu = g.createLinearGradient(0, 0, 0, H * 0.7);
      gu.addColorStop(0, 'rgba(22,40,48,0.55)');
      gu.addColorStop(0.6, 'rgba(54,52,62,0.45)');
      gu.addColorStop(1, 'rgba(96,64,62,0.4)');
      g.fillStyle = gu; g.fillRect(0, 0, W, H);
      g.save();
      g.translate(sunX, sunRidgeY);
      g.scale(1, 0.6);
      var R = Math.max(W * 0.8, H);
      var gd = g.createRadialGradient(0, 0, 0, 0, 0, R);
      gd.addColorStop(0, 'rgba(255,196,156,0.92)');
      gd.addColorStop(0.1, 'rgba(255,155,118,0.62)');
      gd.addColorStop(0.3, 'rgba(160,82,78,0.3)');
      gd.addColorStop(0.6, 'rgba(43,28,23,0.12)');
      gd.addColorStop(1, 'rgba(11,23,22,0)');
      g.fillStyle = gd;
      g.fillRect(-sunX - 10, -sunRidgeY / 0.6 - 10, W + 20, H / 0.6 + 20);
      g.restore();

      // Ridges: far pale and mixed toward the horizon, front near black-teal.
      function layer(prof, pines, colL, colR, shade, rim, rimA, extra) {
        var top = Infinity;
        for (var j = 0; j < n; j++) if (prof[j] < top) top = prof[j];
        for (j = 0; j < pines.length; j++) top = Math.min(top, pines[j][1] - pines[j][2]);
        if (extra) for (j = 0; j < lamps.length; j++) top = Math.min(top, lamps[j].fy - lamps[j].h);
        var x0 = -M, y0 = Math.floor(top - M - 2), w = W + 2 * M, h = H + M - y0;
        var c = canvasOf(w * dpr, h * dpr), lg = c.getContext('2d');
        lg.setTransform(dpr, 0, 0, dpr, -x0 * dpr, -y0 * dpr);
        lg.beginPath();
        lg.moveTo(xs[0], H + M);
        for (j = 0; j < n; j++) lg.lineTo(xs[j], prof[j]);
        lg.lineTo(xs[n - 1], H + M);
        lg.closePath();
        for (j = 0; j < pines.length; j++) pinePath(lg, pines[j][0], pines[j][1], pines[j][2]);
        var gh = lg.createLinearGradient(0, 0, W, 0);
        gh.addColorStop(0, colL); gh.addColorStop(1, colR);
        lg.fillStyle = gh; lg.fill();
        var gs = lg.createLinearGradient(0, top, 0, H);
        gs.addColorStop(0, 'rgba(4,10,10,0)'); gs.addColorStop(1, 'rgba(4,10,10,' + shade + ')');
        lg.fillStyle = gs; lg.fill();
        // Rim light on the slopes that face the sun (falling away to the right).
        lg.lineWidth = Math.max(1, 1.2 * u); lg.lineCap = 'round'; lg.strokeStyle = rim;
        for (j = 0; j < n - 1; j++) {
          var dy = prof[j + 1] - prof[j];
          if (dy <= 0) continue;
          var prox = Math.exp(-Math.abs(xs[j] - sunX) / (0.45 * W));
          var a = rimA * clamp((dy / STEP) * 1.6, 0, 1) * (0.25 + 0.75 * prox);
          if (a < 0.01) continue;
          lg.globalAlpha = a;
          lg.beginPath(); lg.moveTo(xs[j], prof[j] + 0.5); lg.lineTo(xs[j + 1], prof[j + 1] + 0.5); lg.stroke();
        }
        lg.globalAlpha = 1;
        if (extra) extra(lg);
        return { c: c, x: x0, y: y0, w: w, h: h };
      }

      var rimK = 0.55 + 0.45 * progress;
      layers = [
        layer(far, [], '#1f3533', '#7a5250', 0.15, '#ffcfa8', 0.55 * rimK),
        layer(mid, midPines, '#132624', '#40302d', 0.3, '#ffb38a', 0.45 * rimK),
        layer(front, frontPines, '#0a1817', '#151614', 0.45, '#ffb38a', 0.35 * rimK, drawRoadDoorPosts)
      ];

      function drawRoadDoorPosts(lg) {
        // Road as a tapering ribbon: a dim outer band and a paler centre line.
        function ribbon(widthMul, cL, cR) {
          var left = [], right = [];
          for (var q = 0; q < rn; q++) {
            var a0 = Math.max(0, q - 1), a1 = Math.min(rn - 1, q + 1);
            var tx = rx[a1] - rx[a0], ty = ry[a1] - ry[a0], tl = Math.hypot(tx, ty) || 1;
            var nx = -ty / tl, ny = tx / tl;
            var hw = Math.max(0.6, 5.5 * u * sc[q] * widthMul) / 2;
            left.push([rx[q] + nx * hw, ry[q] + ny * hw]);
            right.push([rx[q] - nx * hw, ry[q] - ny * hw]);
          }
          lg.beginPath();
          lg.moveTo(left[0][0], left[0][1]);
          for (q = 1; q < rn; q++) lg.lineTo(left[q][0], left[q][1]);
          for (q = rn - 1; q >= 0; q--) lg.lineTo(right[q][0], right[q][1]);
          lg.closePath();
          var gr = lg.createLinearGradient(0, 0, door.x, 0);
          gr.addColorStop(0, cL); gr.addColorStop(1, cR);
          lg.fillStyle = gr; lg.fill();
        }
        ribbon(1, 'rgba(206,196,176,0.2)', 'rgba(255,196,160,0.42)');
        ribbon(0.4, 'rgba(235,225,205,0.15)', 'rgba(255,214,180,0.4)');

        // Door: a stone arch, then either a shut wooden door leaking light or an open one.
        var dw = door.w, dh = door.h, cx = door.x, base = door.base;
        lg.fillStyle = '#1b2523';
        archPath(lg, cx, base + 0.5 * u, dw + 4.5 * u, dh + 3.5 * u); lg.fill();
        lg.strokeStyle = 'rgba(255,179,138,0.35)'; lg.lineWidth = Math.max(1, 0.9 * u);
        lg.beginPath();
        lg.arc(cx, base - dh + dw / 2, dw / 2 + 2.2 * u, -Math.PI / 2, 0);
        lg.lineTo(cx + dw / 2 + 2.2 * u, base);
        lg.stroke();
        var gp;
        if (doorOpen) {
          gp = lg.createLinearGradient(0, base - dh, 0, base);
          gp.addColorStop(0, '#fff7e6'); gp.addColorStop(0.6, '#ffe2b4'); gp.addColorStop(1, '#ffc488');
          lg.fillStyle = gp;
          archPath(lg, cx, base, dw, dh); lg.fill();
        } else {
          // Light behind the door shows round its edge, at the sill and down the middle seam.
          lg.fillStyle = '#ffcf9a';
          archPath(lg, cx, base, dw, dh); lg.fill();
          gp = lg.createLinearGradient(0, base - dh, 0, base);
          gp.addColorStop(0, '#3b2619'); gp.addColorStop(1, '#22150e');
          lg.fillStyle = gp;
          var inset = Math.max(0.7, 0.75 * u);
          archPath(lg, cx, base - inset * 1.2, dw - inset * 2, dh - inset * 2.2); lg.fill();
          lg.strokeStyle = 'rgba(0,0,0,0.4)'; lg.lineWidth = Math.max(0.6, 0.6 * u);
          lg.beginPath();
          lg.moveTo(cx - dw / 4, base - dh + 3 * u); lg.lineTo(cx - dw / 4, base - inset);
          lg.moveTo(cx + dw / 4, base - dh + 3 * u); lg.lineTo(cx + dw / 4, base - inset);
          lg.stroke();
          lg.strokeStyle = 'rgba(255,214,160,0.85)'; lg.lineWidth = Math.max(0.6, 0.55 * u);
          lg.beginPath(); lg.moveTo(cx, base - dh + inset * 2); lg.lineTo(cx, base - inset); lg.stroke();
          lg.fillStyle = '#c9a06a';
          lg.beginPath(); lg.arc(cx + dw * 0.18, base - dh * 0.42, Math.max(0.8, 0.8 * u), 0, TAU); lg.fill();
        }
        lg.fillStyle = '#26302d';
        lg.beginPath(); lg.ellipse(cx, base + 0.8 * u, dw * 0.75, 1.6 * u, 0, 0, TAU); lg.fill();

        // Lantern posts in dark iron: pole, arm, and the lantern's frame.
        for (var j = 0; j < lamps.length; j++) {
          var lp = lamps[j], hh = lp.h, lw = Math.max(1, hh * 0.055);
          // Unlit posts take a cold edge so they read against the dark ground.
          lg.strokeStyle = lp.lit ? '#1c2422' : '#2e3a37'; lg.fillStyle = lg.strokeStyle;
          lg.lineCap = 'round';
          lg.lineWidth = lw;
          lg.beginPath(); lg.moveTo(lp.fx, lp.fy); lg.lineTo(lp.fx, lp.fy - hh * 0.92);
          lg.quadraticCurveTo(lp.fx, lp.fy - hh, lp.fx + hh * 0.1, lp.fy - hh);
          lg.lineTo(lp.x, lp.fy - hh); lg.stroke();
          lg.lineWidth = Math.max(0.6, lw * 0.5);
          lg.beginPath(); lg.moveTo(lp.x, lp.fy - hh); lg.lineTo(lp.x, lp.y - hh * 0.1); lg.stroke();
          var bw = hh * 0.13, bh = hh * 0.17;
          lg.fillRect(lp.x - bw * 0.65, lp.y - bh * 0.62, bw * 1.3, bh * 0.14);
          lg.fillRect(lp.x - bw * 0.5, lp.y + bh * 0.42, bw, bh * 0.14);
          lg.fillStyle = lp.lit ? '#8a5a2c' : '#18201f';
          lg.fillRect(lp.x - bw / 2, lp.y - bh * 0.48, bw, bh * 0.9);
          lg.strokeStyle = lp.lit ? 'rgba(163,181,176,0.25)' : 'rgba(163,181,176,0.5)';
          lg.lineWidth = Math.max(0.5, lw * 0.35);
          lg.strokeRect(lp.x - bw / 2, lp.y - bh * 0.48, bw, bh * 0.9);
          lg.fillStyle = lp.lit ? '#1c2422' : '#2e3a37';
          lg.fillRect(lp.fx - lw * 1.4, lp.fy - lw * 0.4, lw * 2.8, lw * 0.9);
        }
      }

      // Crescent moon, lit on the side toward the hidden sun.
      moonR = 8 * u; moonX = W * 0.3; moonY = H * 0.46;
      var mp = Math.ceil((moonR * 2 + 4) * dpr);
      moon = canvasOf(mp, mp);
      var mg = moon.getContext('2d');
      mg.scale(dpr, dpr);
      var mc = moonR + 2;
      mg.fillStyle = '#e9efe9';
      mg.beginPath(); mg.arc(mc, mc, moonR, 0, TAU); mg.fill();
      mg.globalCompositeOperation = 'destination-out';
      mg.beginPath(); mg.arc(mc - moonR * 0.42, mc - moonR * 0.2, moonR * 0.93, 0, TAU); mg.fill();

      // Stars: denser and brighter on the left, fading toward the dawn.
      stars = [];
      for (k = 0; k < 150; k++) {
        var sx = W * Math.pow(rnd(), 1.35), sy = H * 0.64 * Math.pow(rnd(), 1.15);
        var fade = 1 - smooth(clamp((sx / W - 0.45) / 0.42, 0, 1));
        var big = rnd() < 0.12;
        var sa = (0.3 + 0.7 * rnd()) * fade * (1 - 0.4 * smooth(sy / (H * 0.64)));
        var sz = (big ? 2 : rnd() < 0.5 ? 1.5 : 1) * clamp(u, 0.8, 1.3);
        var sp = 0.6 + 1.6 * rnd(), sph = rnd() * TAU;
        if (sa > 0.04) stars.push([sx, sy, sz, sa, sp, sph]);
      }

      // Fireflies and embers in the foreground.
      motes = [];
      for (k = 0; k < 25; k++) {
        motes.push({
          x: W * rnd(), y: H * (0.55 + 0.43 * rnd()),
          ax: (10 + 22 * rnd()) * u, ay: (6 + 12 * rnd()) * u,
          fx: 0.03 + 0.08 * rnd(), fy: 0.04 + 0.09 * rnd(),
          ph: rnd() * TAU, ph2: rnd() * TAU, sp: 0.7 + 1.2 * rnd(),
          s: (1.6 + 1.6 * rnd()) * u
        });
      }

      // Motes drifting out of an open door.
      doorMotes = [];
      for (k = 0; k < 22; k++) {
        doorMotes.push({ ox: (rnd() - 0.5) * 0.8, dx: -0.6 - 2.6 * rnd(), dy: -0.3 - 1.5 * rnd(),
          per: 3 + 4 * rnd(), ph: rnd(), s: (1.2 + 1.6 * rnd()) * u, wob: rnd() * TAU });
      }

      // Snow: three sizes, the larger ones nearer, faster and swaying wider.
      flakes = [];
      if (snowOn) {
        var count = Math.min(420, Math.round((W * H) / 5200));
        for (k = 0; k < count; k++) {
          var tier = rnd() < 0.55 ? 0 : rnd() < 0.7 ? 1 : 2;
          flakes.push({
            x: rnd() * (W + 40), y: rnd() * (H + 20), tier: tier,
            d: [1.6, 2.6, 3.8][tier] * clamp(u, 0.8, 1.3) * (0.85 + 0.3 * rnd()),
            v: [13, 20, 30][tier] * (0.8 + 0.4 * rnd()),
            amp: [5, 9, 15][tier] * (0.6 + 0.8 * rnd()), fq: 0.15 + 0.3 * rnd(), ph: rnd() * TAU,
            a: [0.32, 0.45, 0.6][tier] * (0.7 + 0.3 * rnd()), par: [3, 7, 13][tier]
          });
        }
      }

      ready = true;
    }

    // Runtime state.
    var raf = 0, dead = false, warned = false, visible = true, last = 0, clock = 0;
    var ptx = 0, pty = 0, pxs = 0, pys = 0;
    var evRnd = mulberry32(seed ^ 0x9e3779b9);
    var nextShoot = 3 + 4 * evRnd(), shoot = null;
    // The traveller: where he stands (0..1 of the road), and what he is doing.
    var pos = progress, runRate = Math.max((1 - progress) / RUN_T, 0.04);
    var mode = progress >= 1 ? 'arrived' : 'idle', clipStart = 0, runPhase = 0;
    var gnomeReady = false;

    if (PD.gnome && PD.gnome.ready && typeof PD.gnome.ready.then === 'function') {
      PD.gnome.ready.then(function () {
        gnomeReady = true;
        if (reduced && !dead) stillFrame();
      }, function () {});
    }

    function drawLayer(L, ox, oy) { ctx.drawImage(L.c, L.x + ox, L.y + oy, L.w, L.h); }

    // The open door's leaf, swung out toward us on its left hinge (taller at the near edge),
    // drawn over the door's light so the glow does not wash it out.
    function drawLeaf(cx, base) {
      var dw = door.w, dh = door.h, hx = cx - dw / 2, ox = hx - dw * 0.62;
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      ctx.fillStyle = '#2c1b12';
      ctx.beginPath();
      ctx.moveTo(hx, base - dh * 0.78); ctx.lineTo(ox, base - dh * 0.98);
      ctx.lineTo(ox, base + dh * 0.07); ctx.lineTo(hx, base);
      ctx.closePath(); ctx.fill();
      ctx.lineWidth = Math.max(0.6, 0.6 * u);
      ctx.strokeStyle = 'rgba(255,205,150,0.55)';
      ctx.beginPath(); ctx.moveTo(ox, base - dh * 0.98); ctx.lineTo(ox, base + dh * 0.07); ctx.stroke();
      ctx.strokeStyle = 'rgba(0,0,0,0.4)';
      ctx.beginPath();
      ctx.moveTo(lerp(hx, ox, 0.33), base - dh * 0.845); ctx.lineTo(lerp(hx, ox, 0.33), base + dh * 0.023);
      ctx.moveTo(lerp(hx, ox, 0.66), base - dh * 0.91); ctx.lineTo(lerp(hx, ox, 0.66), base + dh * 0.046);
      ctx.stroke();
    }

    function drawTraveller(t, still, fr) {
      var p = roadAt(pos);
      var h = 40 * u * p[2];
      h = Math.max(h, W >= 700 ? 38 : 26);
      var gx = p[0] + fr[0], gy = p[1] + fr[1];
      var clip = mode === 'run' ? 'run' : mode === 'arrived' ? 'wave' : 'idle';
      var ct = still ? 0 : t - clipStart;

      // A soft warm light round him so he reads against the dark ground.
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.28;
      var hs = h * 2.2;
      ctx.drawImage(warmGlow, gx - hs / 2, gy - h * 0.5 - hs / 2, hs, hs);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;

      if (gnomeReady && PD.gnome && typeof PD.gnome.draw === 'function') {
        var drew = false;
        ctx.save();
        try { drew = PD.gnome.draw(ctx, gx, gy, h, clip, ct, 1) === true; }
        catch (e) {
          // A failing model costs the model, not the scene: the silhouette takes over for good.
          gnomeReady = false;
          try { console.warn('PD.sky: PD.gnome.draw failed, using the silhouette', e); } catch (_) {}
        }
        ctx.restore();
        ctx.globalCompositeOperation = 'source-over';
        ctx.globalAlpha = 1;
        if (drew) return;
      }

      // The silhouette: idle (also at the door, where it has no wave) or running.
      var running = mode === 'run' && !still;
      var pose = running ? walkPose(runPhase, 0.78, 0.1, 0.06, t) : idlePose(still ? 0 : t);
      var hand = handPos(pose);
      var lux = hand[0] + Math.sin(pose.swing) * 0.09, luy = hand[1] + Math.cos(pose.swing) * 0.09 + 0.04;
      var lean = running ? 0.14 : 0;
      var cl = Math.cos(lean), sl = Math.sin(lean);
      var lwx = gx + h * (lux * cl - luy * sl), lwy = gy + h * (lux * sl + luy * cl);

      var lflick = 0.85 + 0.15 * Math.sin(t * 9.7 + 0.5);
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.5 * lflick;
      var ls = h * 2.4;
      ctx.drawImage(warmGlow, lwx - ls / 2, lwy - ls / 2, ls, ls);

      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      ctx.save();
      ctx.translate(gx, gy);
      ctx.rotate(lean);
      ctx.scale(h, h);
      var inv = 1 / h;
      ctx.save(); ctx.translate(-0.8 * inv, 0); gnomeShape(ctx, pose, 'rgba(163,181,176,0.35)'); ctx.restore();
      ctx.save(); ctx.translate(1.0 * inv, -0.4 * inv); gnomeShape(ctx, pose, 'rgba(255,179,138,0.6)'); ctx.restore();
      gnomeShape(ctx, pose, '#06100f');
      ctx.fillStyle = '#ffd9a0';
      ctx.fillRect(lux - 0.017, luy - 0.025, 0.034, 0.045);
      ctx.restore();

      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.8 * lflick;
      var cs = Math.max(4, h * 0.45);
      ctx.drawImage(moteGlow, lwx - cs / 2, lwy - cs / 2, cs, cs);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
    }

    function draw(t, still) {
      if (!ready) return;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      var px = still ? 0 : pxs, py = still ? 0 : pys;
      function off(a) { return [-px * a * u, -py * a * u * 0.5]; }

      // pe: how far the sun is up. It stays under the ridge for the first stretch of the plan,
      // its glow leaking over the crest, then climbs steadily to full height at the door.
      var prog = progress, pe = Math.pow(prog, 1.25);
      ctx.drawImage(skyCold, 0, 0, W, H);
      ctx.globalAlpha = 0.22 + 0.78 * prog;
      ctx.drawImage(skyWarm, 0, 0, W, H);

      var so = off(2);
      var top = sunRidgeY - Math.min(H * 0.28, sunRidgeY * 0.6);
      var sunY = lerp(sunRidgeY + sunR * 2.2, top, pe);
      var sx = sunX + so[0], sy = sunY + so[1];

      // Dawn spreading along the horizon as the sun nears and clears it.
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.1 + 0.26 * pe;
      ctx.drawImage(warmGlow, sx - W * 0.55, sunRidgeY - H * 0.22, W * 1.1, H * 0.44);

      // Stars, thinning as the sky warms.
      ctx.globalCompositeOperation = 'source-over';
      var st = off(1), starK = 1 - 0.8 * sstep(0.2, 1, prog);
      ctx.fillStyle = '#e9efe9';
      for (var i = 0; i < stars.length; i++) {
        var s = stars[i];
        ctx.globalAlpha = s[3] * starK * (still ? 0.8 : 0.55 + 0.45 * Math.sin(t * s[4] + s[5]));
        ctx.fillRect(s[0] + st[0] - s[2] / 2, s[1] + st[1] - s[2] / 2, s[2], s[2]);
      }

      // Shooting star, while it is still night enough.
      if (!still && prog < 0.85) {
        if (!shoot && t >= nextShoot) {
          var dir = evRnd() < 0.5 ? 0.38 : Math.PI - 0.38;
          dir += (evRnd() - 0.5) * 0.3;
          var spd = (380 + 220 * evRnd()) * u;
          shoot = { x: W * (0.08 + 0.6 * evRnd()), y: H * (0.04 + 0.3 * evRnd()), vx: Math.cos(dir) * spd, vy: Math.sin(dir) * spd,
            age: 0, life: 0.7 + 0.4 * evRnd(), born: t };
        }
        if (shoot) {
          shoot.age = t - shoot.born;
          if (shoot.age > shoot.life) { shoot = null; nextShoot = t + 6 + 6 * evRnd(); }
          else {
            var env = Math.sin(Math.PI * shoot.age / shoot.life) * starK;
            var hx = shoot.x + shoot.vx * shoot.age, hy = shoot.y + shoot.vy * shoot.age;
            var vl = Math.hypot(shoot.vx, shoot.vy) || 1, tl = 70 * u * (0.4 + 0.6 * env);
            var tx = hx - (shoot.vx / vl) * tl, ty = hy - (shoot.vy / vl) * tl;
            var gs = ctx.createLinearGradient(tx, ty, hx, hy);
            gs.addColorStop(0, 'rgba(233,239,233,0)');
            gs.addColorStop(1, 'rgba(233,239,233,' + (0.85 * env).toFixed(3) + ')');
            ctx.globalAlpha = 1;
            ctx.strokeStyle = gs; ctx.lineWidth = Math.max(1, 1.2 * u); ctx.lineCap = 'round';
            ctx.beginPath(); ctx.moveTo(tx, ty); ctx.lineTo(hx, hy); ctx.stroke();
          }
        }
      }

      // Moon, paling with the day.
      var mo = off(1.5), moonK = 1 - 0.6 * sstep(0.3, 1, prog);
      ctx.globalAlpha = 0.1 * moonK;
      ctx.drawImage(coolGlow, moonX + mo[0] - moonR * 3, moonY + mo[1] - moonR * 3, moonR * 6, moonR * 6);
      ctx.globalAlpha = 0.5 * moonK;
      ctx.drawImage(moon, moonX + mo[0] - moonR - 2, moonY + mo[1] - moonR - 2, moonR * 2 + 4, moonR * 2 + 4);

      // Sun: glow, rays once well up, disc; the far ridge drawn next hides what is below it.
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.35 + 0.5 * pe;
      var gr = sunR * (9 + 4 * pe);
      ctx.drawImage(sunGlow, sx - gr / 2, sy - gr / 2, gr, gr);
      var rayK = sstep(0.45, 1, prog);
      if (rayK > 0.01) {
        ctx.save();
        ctx.translate(sx, sy);
        ctx.rotate(t * 0.02);
        ctx.globalAlpha = 0.24 * rayK;
        var rr = sunR * (6 + 4 * rayK);
        ctx.drawImage(rays, -rr, -rr, rr * 2, rr * 2);
        ctx.restore();
      }
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      ctx.fillStyle = '#ffe3c8';
      ctx.beginPath(); ctx.arc(sx, sy, sunR, 0, TAU); ctx.fill();
      ctx.fillStyle = '#fff5ea';
      ctx.beginPath(); ctx.arc(sx, sy, sunR * 0.78, 0, TAU); ctx.fill();

      // Ridges.
      var fo = off(3), mo2 = off(6), fr = off(10);
      drawLayer(layers[0], fo[0], fo[1]);
      drawLayer(layers[1], mo2[0], mo2[1]);
      drawLayer(layers[2], fr[0], fr[1]);

      // The door's light.
      var flick = still ? 0.9 : 0.86 + 0.09 * Math.sin(t * 7.3) + 0.05 * Math.sin(t * 13.1 + 1.3);
      var dcx = door.x + fr[0], dbase = door.base + fr[1], dmid = dbase - door.h * 0.5;
      ctx.globalCompositeOperation = 'lighter';
      if (doorOpen) {
        ctx.globalAlpha = clamp(0.75 * flick, 0, 1);
        var ds = door.h * 7;
        ctx.drawImage(warmGlow, dcx - ds / 2, dmid - ds / 2, ds, ds);
        // Rays fan up and out of the doorway, held above the sill.
        ctx.save();
        ctx.beginPath(); ctx.rect(dcx - door.h * 6, dmid - door.h * 6, door.h * 12, door.h * 6 + door.h * 0.55); ctx.clip();
        ctx.translate(dcx, dmid);
        ctx.rotate(still ? 0 : t * 0.03);
        ctx.globalAlpha = 0.55 * flick;
        var dr = door.h * 4.2;
        ctx.drawImage(doorRays, -dr, -dr, dr * 2, dr * 2);
        ctx.restore();
        // Light thrown down the road in front.
        ctx.globalAlpha = clamp(0.6 * flick, 0, 1);
        var pw = door.w * 11, ph = door.w * 2.6;
        ctx.drawImage(warmGlow, dcx - pw * 0.62, dbase + 1.5 * u - ph / 2, pw, ph);
        ctx.globalAlpha = 0.5 * flick;
        ctx.fillStyle = 'rgba(255,240,214,0.7)';
        archPath(ctx, dcx, dbase, door.w, door.h); ctx.fill();
        drawLeaf(dcx, dbase);
        ctx.globalCompositeOperation = 'lighter';
        // Motes drifting out.
        for (i = 0; i < doorMotes.length; i++) {
          var dm = doorMotes[i];
          var age = still ? dm.ph : ((t / dm.per + dm.ph) % 1);
          var mx = dcx + dm.ox * door.w + dm.dx * door.h * age + Math.sin(t * 1.3 + dm.wob) * 2 * u;
          var my = dmid + door.h * 0.2 + dm.dy * door.h * age;
          var ma = Math.sin(Math.PI * age);
          ctx.globalAlpha = 0.85 * ma;
          var msz = dm.s * 3;
          ctx.drawImage(moteGlow, mx - msz / 2, my - msz / 2, msz, msz);
        }
      } else {
        ctx.globalAlpha = clamp(0.32 * flick, 0, 1);
        var ds2 = door.h * 3.2;
        ctx.drawImage(warmGlow, dcx - ds2 / 2, dmid - ds2 / 2, ds2, ds2);
        ctx.globalAlpha = clamp(0.3 * flick, 0, 1);
        var pw2 = door.w * 5, ph2 = door.w * 1.4;
        ctx.drawImage(warmGlow, dcx - pw2 / 2, dbase + 0.5 * u - ph2 / 2, pw2, ph2);
        // The cracks brighten and dim with the fire inside.
        ctx.globalAlpha = clamp((flick - 0.78) * 2.2, 0, 1);
        ctx.strokeStyle = 'rgba(255,226,180,0.9)'; ctx.lineWidth = Math.max(0.6, 0.5 * u);
        ctx.beginPath();
        ctx.moveTo(dcx, dbase - door.h + 1.6 * u); ctx.lineTo(dcx, dbase - 0.7 * u);
        ctx.moveTo(dcx - door.w * 0.45, dbase - 0.4 * u); ctx.lineTo(dcx + door.w * 0.45, dbase - 0.4 * u);
        ctx.stroke();
      }

      // Lanterns: lit ones glow and pool light on the ground; unlit ones are only their iron.
      for (i = 0; i < lamps.length; i++) {
        var lp = lamps[i];
        if (!lp.lit) continue;
        var lf = still ? 0.92 : 0.84 + 0.1 * Math.sin(t * 8.3 + lp.ph) + 0.06 * Math.sin(t * 17.9 + lp.ph * 2.1);
        var lx = lp.x + fr[0], ly = lp.y + fr[1];
        ctx.globalAlpha = 0.45 * lf;
        var pool = lp.h * 1.9, poolH = lp.h * 0.42;
        ctx.drawImage(lampGlow, lp.x + fr[0] - pool * 0.55, lp.fy + fr[1] - poolH / 2, pool, poolH);
        ctx.globalAlpha = 0.7 * lf;
        var lg2 = lp.h * 1.5;
        ctx.drawImage(lampGlow, lx - lg2 / 2, ly - lg2 / 2, lg2, lg2);
        ctx.globalAlpha = 1;
        var bw = lp.h * 0.1, bh = lp.h * 0.13;
        ctx.globalCompositeOperation = 'source-over';
        ctx.fillStyle = lf > 0.9 ? '#ffe9bf' : '#ffd99a';
        ctx.fillRect(lx - bw / 2, ly - bh * 0.5, bw, bh * 0.85);
        ctx.globalCompositeOperation = 'lighter';
      }

      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      drawTraveller(t, still, fr);

      // Fireflies, fewer as the day comes.
      ctx.globalCompositeOperation = 'lighter';
      var mf = off(14), fireK = 1 - 0.6 * sstep(0.4, 1, prog);
      for (i = 0; i < motes.length; i++) {
        var m = motes[i];
        var mx2 = m.x + Math.sin(t * m.fx * TAU + m.ph) * m.ax + mf[0];
        var my2 = m.y + Math.sin(t * m.fy * TAU + m.ph * 1.7) * m.ay + mf[1];
        var pulse = Math.pow(0.5 + 0.5 * Math.sin(t * m.sp + m.ph2), 3);
        var a = (0.12 + 0.88 * pulse) * fireK;
        ctx.globalAlpha = 0.55 * a;
        var big = m.s * 5;
        ctx.drawImage(moteGlow, mx2 - big / 2, my2 - big / 2, big, big);
        ctx.globalAlpha = a;
        var small = m.s * 1.6;
        ctx.drawImage(moteGlow, mx2 - small / 2, my2 - small / 2, small, small);
      }

      // Snow over everything; in a still frame only a sparse handful.
      if (flakes.length) {
        ctx.globalCompositeOperation = 'source-over';
        var stepN = still ? 4 : 1;
        for (i = 0; i < flakes.length; i += stepN) {
          var f = flakes[i];
          var fy = (f.y + f.v * t) % (H + 20) - 10;
          var fxp = f.x + Math.sin(t * f.fq * TAU + f.ph) * f.amp - px * f.par * u;
          fxp = ((fxp % (W + 40)) + (W + 40)) % (W + 40) - 20;
          ctx.globalAlpha = f.a;
          ctx.drawImage(flakeSprite, fxp - f.d, fy - f.d - py * f.par * u * 0.5, f.d * 2, f.d * 2);
        }
      }

      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
    }

    function step(dt) {
      if (mode === 'run') {
        var p = roadAt(pos);
        pos += runRate * dt;
        // The silhouette's stride follows his speed on screen.
        var span = (road.s1 - road.s0) * runRate * p[2];
        runPhase += dt * clamp(Math.PI * span / (0.6 * 26 * u * p[2]), 6, 18);
        if (pos >= 1) { pos = 1; mode = 'arrived'; clipStart = clock; }
      }
    }

    function fail(e) {
      dead = true;
      if (raf) { cancelAnimationFrame(raf); raf = 0; }
      if (!warned) { warned = true; try { console.warn('PD.sky: stopped after an error', e); } catch (_) {} }
    }

    function frame(now) {
      raf = 0;
      if (dead) return;
      try {
        var dt = Math.min(0.1, Math.max(0, (now - last) / 1000));
        last = now;
        clock += dt;
        var k = Math.min(1, dt * 3);
        pxs += (ptx - pxs) * k; pys += (pty - pys) * k;
        if (ready) step(dt);
        draw(clock, false);
      } catch (e) { fail(e); return; }
      if (!dead) raf = requestAnimationFrame(frame);
      updateRunning();
    }

    function updateRunning() {
      var should = !reduced && !dead && visible && !document.hidden;
      if (should && !raf) { last = performance.now(); raf = requestAnimationFrame(frame); }
      else if (!should && raf) { cancelAnimationFrame(raf); raf = 0; }
    }

    function stillFrame() {
      if (dead) return;
      try { draw(0, true); } catch (e) { fail(e); }
    }

    function onResize() {
      if (dead) return;
      // Resizing a canvas clears it, and ResizeObserver runs after this frame's draw, so
      // redraw at once rather than show a blank frame.
      try { build(); placeSpots(); draw(reduced ? 0 : clock, reduced); } catch (e) { fail(e); }
    }

    function onPointer(e) {
      var w = window.innerWidth || 1, h = window.innerHeight || 1;
      ptx = clamp((e.clientX / w) * 2 - 1, -1, 1);
      pty = clamp((e.clientY / h) * 2 - 1, -1, 1);
    }
    function onVisibility() { updateRunning(); }

    var ro = null, io = null;
    if (window.ResizeObserver) { ro = new ResizeObserver(onResize); ro.observe(el); }
    else window.addEventListener('resize', onResize);
    if (window.IntersectionObserver) {
      io = new IntersectionObserver(function (entries) {
        var en = entries[entries.length - 1];
        visible = !!(en && en.isIntersecting);
        updateRunning();
      });
      io.observe(el);
    }
    document.addEventListener('visibilitychange', onVisibility);
    if (finePointer && !reduced) window.addEventListener('pointermove', onPointer, { passive: true });

    build();
    placeSpots();
    if (reduced) stillFrame(); else updateRunning();

    return {
      destroy: function () {
        dead = true;
        if (raf) { cancelAnimationFrame(raf); raf = 0; }
        if (ro) ro.disconnect(); else window.removeEventListener('resize', onResize);
        if (io) io.disconnect();
        document.removeEventListener('visibilitychange', onVisibility);
        window.removeEventListener('pointermove', onPointer);
        document.removeEventListener('click', onDocTap);
        if (tipLayer.parentNode) tipLayer.parentNode.removeChild(tipLayer);
        if (canvas.parentNode) canvas.parentNode.removeChild(canvas);
        if (madeRelative) el.style.position = '';
      },
      setRunning: function (on) {
        if (dead) return;
        try {
          if (on) {
            if (mode === 'idle') { mode = pos >= 1 ? 'arrived' : 'run'; clipStart = clock; }
            // With motion reduced there is no run to watch: he is simply at the door.
            if (reduced) { pos = 1; mode = 'arrived'; stillFrame(); }
          } else if (mode === 'run') {
            mode = 'idle'; clipStart = clock;
          }
        } catch (e) { fail(e); }
      }
    };
  }

  PD.sky = { mount: mount };
})();
