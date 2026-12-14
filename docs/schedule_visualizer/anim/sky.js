/* sky.js: the hero's night-to-dawn scene for "The road to the door".
   A canvas behind the hero text: a dark sky warming to dawn on the right, stars, a faint
   crescent, a sun rising behind the far ridge, three ridges, and a small gnome walking a
   winding road to a lit door. Usage: PD.sky.mount(el, { seed }) returns { destroy() }.
   Static layers are pre-rendered on resize; each frame only draws what moves. */
(function () {
  'use strict';

  var PD = (window.PD = window.PD || {});

  var WALK_T = 34;   // seconds for the whole road
  var FADE_T = 1.2;  // fading through the door
  var WAIT_T = 4;    // pause before the next walk
  var SUN_T = 25;    // seconds for the sun to finish rising
  var STEP = 3;      // ridge profile sample spacing, CSS px
  var TAU = Math.PI * 2;

  // Road control points as fractions of width and height; the last one is the door's sill.
  var ROAD = [
    [-0.03, 1.06], [0.10, 0.96], [0.24, 0.925], [0.36, 0.965], [0.50, 0.905],
    [0.60, 0.865], [0.68, 0.89], [0.76, 0.835], [0.82, 0.785], [0.865, 0.745]
  ];
  var DOOR_X = 0.865;
  var HILL_X = 0.885;

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function lerp(a, b, t) { return a + (b - a) * t; }
  function smooth(t) { return t * t * (3 - 2 * t); }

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
  function raySprite(px, rnd) {
    var c = canvasOf(px, px), g = c.getContext('2d'), r = px / 2;
    g.translate(r, r);
    var gr = g.createRadialGradient(0, 0, 0, 0, 0, r);
    gr.addColorStop(0, 'rgba(255,214,170,0.55)');
    gr.addColorStop(0.3, 'rgba(255,179,138,0.2)');
    gr.addColorStop(1, 'rgba(255,138,107,0)');
    g.fillStyle = gr;
    g.beginPath();
    var n = 16;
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

  // The traveller, in unit space: feet at (0,0), facing +x, about 1.18 tall.
  function handPos(ph, bob) { return [0.21 + Math.sin(ph) * 0.02, -0.45 + bob]; }
  function gnomeLeg(c, hx, bob, a, lift) {
    var hy = -0.28 + bob;
    var fx = hx + Math.sin(a) * 0.26, fy = hy + Math.cos(a) * 0.26 - lift;
    c.lineWidth = 0.085;
    c.beginPath(); c.moveTo(hx, hy); c.lineTo(fx, fy); c.stroke();
    c.lineWidth = 0.07;
    c.beginPath(); c.moveTo(fx - 0.01, fy - 0.012); c.lineTo(fx + 0.06, fy - 0.012); c.stroke();
  }
  function gnomeShape(c, ph, swing, col) {
    var bob = -Math.abs(Math.sin(ph)) * 0.035;
    c.fillStyle = c.strokeStyle = col;
    c.lineCap = 'round'; c.lineJoin = 'round';
    var a = Math.sin(ph) * 0.5;
    gnomeLeg(c, -0.035, bob, -a, Math.max(0, -Math.cos(ph)) * 0.06);
    gnomeLeg(c, 0.035, bob, a, Math.max(0, Math.cos(ph)) * 0.06);
    // cloak, billowing back a little
    var sw = Math.sin(ph * 2) * 0.012;
    c.beginPath();
    c.moveTo(-0.08, -0.63 + bob);
    c.quadraticCurveTo(-0.17 + sw, -0.45 + bob, -0.23 + sw, -0.25 + bob);
    c.quadraticCurveTo(-0.02, -0.2 + bob, 0.16, -0.26 + bob);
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
    var tipX = -0.25 - Math.sin(ph) * 0.015, tipY = -1.17 + bob;
    c.beginPath();
    c.moveTo(-0.16, -0.74 + bob);
    c.quadraticCurveTo(-0.08, -0.93 + bob, tipX, tipY);
    c.quadraticCurveTo(0.06, -0.95 + bob, 0.18, -0.75 + bob);
    c.quadraticCurveTo(0.01, -0.71 + bob, -0.16, -0.74 + bob);
    c.fill();
    // arm, string and lantern frame
    var hand = handPos(ph, bob);
    c.lineWidth = 0.06;
    c.beginPath(); c.moveTo(0.05, -0.58 + bob); c.quadraticCurveTo(0.13, -0.56 + bob, hand[0], hand[1]); c.stroke();
    var lx = hand[0] + Math.sin(swing) * 0.09, ly = hand[1] + Math.cos(swing) * 0.09;
    c.lineWidth = 0.018;
    c.beginPath(); c.moveTo(hand[0], hand[1]); c.lineTo(lx, ly); c.stroke();
    c.fillRect(lx - 0.03, ly, 0.06, 0.08);
  }

  function mount(el, opts) {
    var noop = { destroy: function () {} };
    try {
      return mountInner(el, opts || {});
    } catch (e) {
      try { console.warn('PD.sky: mount failed', e); } catch (_) {}
      return noop;
    }
  }

  function mountInner(el, opts) {
    if (!el || !el.appendChild) return { destroy: function () {} };
    var seed = typeof opts.seed === 'number' ? opts.seed | 0 : 20261212;

    var madeRelative = false;
    if (window.getComputedStyle(el).position === 'static') { el.style.position = 'relative'; madeRelative = true; }

    var canvas = document.createElement('canvas');
    canvas.setAttribute('aria-hidden', 'true');
    canvas.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;z-index:0;pointer-events:none;display:block';
    el.insertBefore(canvas, el.firstChild);
    var ctx = canvas.getContext('2d');
    if (!ctx) { canvas.remove(); return { destroy: function () {} }; }

    var reduced = !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
    var finePointer = !!(window.matchMedia && window.matchMedia('(hover: hover) and (pointer: fine)').matches);

    // Size-independent sprites, made once.
    var spriteRnd = mulberry32(seed ^ 0x51ab);
    var warmGlow = radialSprite(256, [[0, 'rgba(255,222,184,1)'], [0.22, 'rgba(255,179,138,0.5)'], [0.55, 'rgba(255,138,107,0.14)'], [1, 'rgba(255,138,107,0)']]);
    var sunGlow = radialSprite(256, [[0, 'rgba(255,236,214,1)'], [0.12, 'rgba(255,200,160,0.6)'], [0.4, 'rgba(255,150,115,0.18)'], [1, 'rgba(255,138,107,0)']]);
    var coolGlow = radialSprite(64, [[0, 'rgba(233,239,233,0.6)'], [1, 'rgba(233,239,233,0)']]);
    var moteGlow = radialSprite(64, [[0, 'rgba(255,236,190,1)'], [0.25, 'rgba(255,190,120,0.55)'], [1, 'rgba(210,142,5,0)']]);
    var rays = raySprite(512, spriteRnd);

    var W = 0, H = 0, dpr = 1, u = 1, M = 16, ready = false;
    var sky = null, moon = null, layers = [], stars = [], motes = [];
    var sunX = 0, sunRidgeY = 0, sunR = 12;
    var moonX = 0, moonY = 0, moonR = 8;
    var road = null; // { x, y, sc, tm, n, v0, cadence }
    var door = { x: 0, base: 0, w: 12, h: 20 };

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
      // Screen speed shrinks with distance, so time accrues as length over scale.
      for (k = 1; k < rn; k++) eff.push(eff[k - 1] + (len[k] - len[k - 1]) / (0.5 * (sc[k] + sc[k - 1])));
      var v0 = eff[rn - 1] / WALK_T;
      var tm = eff.map(function (e) { return e / v0; });
      var h0 = 26 * u;
      road = { x: rx, y: ry, sc: sc, tm: tm, n: rn, cadence: clamp(Math.PI * v0 / (0.42 * h0), 5, 11) };

      door.x = DOOR_X * W; door.base = ROAD[ROAD.length - 1][1] * H;
      door.w = 13 * u; door.h = 21 * u;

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

      // Sky gradient, pre-rendered at up to 1x (a smooth field scales up cleanly).
      var sd = Math.min(dpr, 1);
      sky = canvasOf(W * sd, H * sd);
      var g = sky.getContext('2d');
      g.scale(sd, sd);
      var gv = g.createLinearGradient(0, 0, 0, H * 0.7);
      gv.addColorStop(0, '#050d0c');
      gv.addColorStop(0.45, '#0b1716');
      gv.addColorStop(0.8, '#14292a');
      gv.addColorStop(1, '#233436');
      g.fillStyle = gv; g.fillRect(0, 0, W, H);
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

      layers = [
        layer(far, [], '#1f3533', '#7a5250', 0.15, '#ffcfa8', 0.55),
        layer(mid, midPines, '#132624', '#40302d', 0.3, '#ffb38a', 0.45),
        layer(front, frontPines, '#0a1817', '#151614', 0.45, '#ffb38a', 0.35, drawRoadAndDoor)
      ];

      function drawRoadAndDoor(lg) {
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

        // Door: a stone arch with a warm, lit panel and a doorstep.
        var dw = door.w, dh = door.h, cx = door.x, base = door.base;
        lg.fillStyle = '#1b2523';
        archPath(lg, cx, base + 0.5 * u, dw + 4.5 * u, dh + 3.5 * u); lg.fill();
        lg.strokeStyle = 'rgba(255,179,138,0.35)'; lg.lineWidth = Math.max(1, 0.9 * u);
        lg.beginPath();
        lg.arc(cx, base - dh + dw / 2, dw / 2 + 2.2 * u, -Math.PI / 2, 0);
        lg.lineTo(cx + dw / 2 + 2.2 * u, base);
        lg.stroke();
        var gp = lg.createLinearGradient(0, base - dh, 0, base);
        gp.addColorStop(0, '#ffd4a6'); gp.addColorStop(1, '#f28a5c');
        lg.fillStyle = gp;
        archPath(lg, cx, base, dw, dh); lg.fill();
        lg.strokeStyle = 'rgba(43,28,23,0.35)'; lg.lineWidth = Math.max(0.6, 0.7 * u);
        lg.beginPath();
        lg.moveTo(cx - dw / 6, base - dh + 2 * u); lg.lineTo(cx - dw / 6, base);
        lg.moveTo(cx + dw / 6, base - dh + 2 * u); lg.lineTo(cx + dw / 6, base);
        lg.stroke();
        lg.fillStyle = '#2b1c17';
        lg.beginPath(); lg.arc(cx + dw * 0.3, base - dh * 0.42, Math.max(0.8, 0.9 * u), 0, TAU); lg.fill();
        lg.fillStyle = '#26302d';
        lg.beginPath(); lg.ellipse(cx, base + 0.8 * u, dw * 0.75, 1.6 * u, 0, 0, TAU); lg.fill();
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
        var sp = 0.6 + 1.6 * rnd(), ph = rnd() * TAU;
        if (sa > 0.04) stars.push([sx, sy, sz, sa, sp, ph]);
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

      ready = true;
    }

    // Runtime state.
    var raf = 0, dead = false, warned = false, visible = true, last = 0, clock = 0;
    var cycleStart = 0;
    var ptx = 0, pty = 0, pxs = 0, pys = 0;
    var evRnd = mulberry32(seed ^ 0x9e3779b9);
    var nextShoot = 3 + 4 * evRnd(), shoot = null;

    function roadAt(tau) {
      var tm = road.tm, lo = 0, hi = road.n - 1;
      if (tau <= 0) return [road.x[0], road.y[0], road.sc[0], 1];
      if (tau >= tm[hi]) return [road.x[hi], road.y[hi], road.sc[hi], road.x[hi] >= road.x[hi - 1] ? 1 : -1];
      while (hi - lo > 1) { var m = (lo + hi) >> 1; if (tm[m] <= tau) lo = m; else hi = m; }
      var f = (tau - tm[lo]) / ((tm[hi] - tm[lo]) || 1);
      return [lerp(road.x[lo], road.x[hi], f), lerp(road.y[lo], road.y[hi], f), lerp(road.sc[lo], road.sc[hi], f),
        road.x[hi] >= road.x[lo] ? 1 : -1];
    }

    function drawLayer(L, ox, oy) { ctx.drawImage(L.c, L.x + ox, L.y + oy, L.w, L.h); }

    function draw(t, still) {
      if (!ready) return;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      var px = still ? 0 : pxs, py = still ? 0 : pys;
      function off(a) { return [-px * a * u, -py * a * u * 0.5]; }

      ctx.drawImage(sky, 0, 0, W, H);

      var prog = still ? 1 : 1 - Math.pow(1 - clamp(t / SUN_T, 0, 1), 3);
      var so = off(2);
      var sunY = lerp(sunRidgeY + sunR * 1.3, sunRidgeY - Math.min(H * 0.28, sunRidgeY * 0.6), prog);
      var sx = sunX + so[0], sy = sunY + so[1];

      // Dawn spreading along the horizon as the sun clears it.
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.12 + 0.22 * prog;
      ctx.drawImage(warmGlow, sx - W * 0.55, sunRidgeY - H * 0.22, W * 1.1, H * 0.44);

      // Stars.
      ctx.globalCompositeOperation = 'source-over';
      var st = off(1);
      ctx.fillStyle = '#e9efe9';
      for (var i = 0; i < stars.length; i++) {
        var s = stars[i];
        ctx.globalAlpha = s[3] * (0.55 + 0.45 * Math.sin(t * s[4] + s[5]));
        ctx.fillRect(s[0] + st[0] - s[2] / 2, s[1] + st[1] - s[2] / 2, s[2], s[2]);
      }

      // Shooting star.
      if (!still) {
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
            var env = Math.sin(Math.PI * shoot.age / shoot.life);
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

      // Moon.
      var mo = off(1.5);
      ctx.globalAlpha = 0.1;
      ctx.drawImage(coolGlow, moonX + mo[0] - moonR * 3, moonY + mo[1] - moonR * 3, moonR * 6, moonR * 6);
      ctx.globalAlpha = 0.5;
      ctx.drawImage(moon, moonX + mo[0] - moonR - 2, moonY + mo[1] - moonR - 2, moonR * 2 + 4, moonR * 2 + 4);

      // Sun: glow, slow rays, disc; the far ridge drawn next hides what is below it.
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.45 + 0.4 * prog;
      var gr = sunR * 12;
      ctx.drawImage(sunGlow, sx - gr / 2, sy - gr / 2, gr, gr);
      ctx.save();
      ctx.translate(sx, sy);
      ctx.rotate(t * 0.02);
      ctx.globalAlpha = 0.12 + 0.18 * prog;
      var rr = sunR * 9;
      ctx.drawImage(rays, -rr, -rr, rr * 2, rr * 2);
      ctx.restore();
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

      // The traveller's walk cycle.
      var cyc = still ? WALK_T * 0.5 : t - cycleStart;
      if (!still && cyc > WALK_T + FADE_T + WAIT_T) { cycleStart = t; cyc = 0; }
      var flare = cyc >= WALK_T ? Math.exp(-(cyc - WALK_T) * 1.6) : 0;

      // Door glow, flicker and the light pooled on the ground.
      var flick = 0.86 + 0.09 * Math.sin(t * 7.3) + 0.05 * Math.sin(t * 13.1 + 1.3);
      var dcx = door.x + fr[0], dbase = door.base + fr[1];
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = clamp(0.4 * flick + 0.55 * flare, 0, 1);
      var ds = door.h * 3.4 * (1 + 0.7 * flare);
      ctx.drawImage(warmGlow, dcx - ds / 2, dbase - door.h * 0.5 - ds / 2, ds, ds);
      ctx.globalAlpha = clamp(0.38 * flick + 0.4 * flare, 0, 1);
      var pw = door.w * 6.5 * (1 + 0.4 * flare), ph = door.w * 1.7;
      ctx.drawImage(warmGlow, dcx - pw / 2, dbase + 0.5 * u - ph / 2, pw, ph);
      ctx.globalAlpha = clamp((flick - 0.8) * 0.9 + 0.5 * flare, 0, 1);
      ctx.fillStyle = 'rgba(255,226,196,0.6)';
      archPath(ctx, dcx, dbase, door.w, door.h); ctx.fill();

      // The traveller.
      if (cyc < WALK_T + FADE_T) {
        var walking = cyc < WALK_T;
        var p = roadAt(Math.min(cyc, WALK_T));
        var fadeA = walking ? 0 : (cyc - WALK_T) / FADE_T;
        var alpha = 1 - fadeA;
        var h = 26 * u * p[2] * (1 - 0.25 * fadeA);
        var gx = p[0] + fr[0], gy = p[1] + fr[1];
        var facing = p[3];
        var phase = (walking ? cyc : WALK_T) * road.cadence;
        var swing = Math.sin(t * 3.1) * 0.25 + Math.sin(phase) * 0.15;
        var bob = -Math.abs(Math.sin(phase)) * 0.035;
        var hand = handPos(phase, bob);
        var lux = hand[0] + Math.sin(swing) * 0.09, luy = hand[1] + Math.cos(swing) * 0.09 + 0.04;
        var lwx = gx + facing * h * lux, lwy = gy + h * luy;

        // Lantern halo first, so he reads as a silhouette against it.
        var lflick = 0.85 + 0.15 * Math.sin(t * 9.7 + 0.5);
        ctx.globalCompositeOperation = 'lighter';
        ctx.globalAlpha = 0.5 * alpha * lflick;
        var hs = h * 2.4;
        ctx.drawImage(warmGlow, lwx - hs / 2, lwy - hs / 2, hs, hs);

        ctx.globalCompositeOperation = 'source-over';
        ctx.globalAlpha = alpha;
        ctx.save();
        ctx.translate(gx, gy);
        ctx.scale(facing * h, h);
        var inv = 1 / h;
        ctx.save(); ctx.translate(-facing * 0.8 * inv, 0); gnomeShape(ctx, phase, swing, 'rgba(163,181,176,0.35)'); ctx.restore();
        ctx.save(); ctx.translate(facing * 1.0 * inv, -0.4 * inv); gnomeShape(ctx, phase, swing, 'rgba(255,179,138,0.6)'); ctx.restore();
        gnomeShape(ctx, phase, swing, '#06100f');
        ctx.fillStyle = '#ffd9a0';
        ctx.fillRect(lux - 0.017, luy - 0.025, 0.034, 0.045);
        ctx.restore();

        ctx.globalCompositeOperation = 'lighter';
        ctx.globalAlpha = 0.8 * alpha * lflick;
        var cs = Math.max(4, h * 0.45);
        ctx.drawImage(moteGlow, lwx - cs / 2, lwy - cs / 2, cs, cs);
      }

      // Fireflies.
      ctx.globalCompositeOperation = 'lighter';
      var mf = off(14);
      for (i = 0; i < motes.length; i++) {
        var m = motes[i];
        var mx = m.x + Math.sin(t * m.fx * TAU + m.ph) * m.ax + mf[0];
        var my = m.y + Math.sin(t * m.fy * TAU + m.ph * 1.7) * m.ay + mf[1];
        var pulse = Math.pow(0.5 + 0.5 * Math.sin(t * m.sp + m.ph2), 3);
        var a = 0.12 + 0.88 * pulse;
        ctx.globalAlpha = 0.55 * a;
        var big = m.s * 5;
        ctx.drawImage(moteGlow, mx - big / 2, my - big / 2, big, big);
        ctx.globalAlpha = a;
        var small = m.s * 1.6;
        ctx.drawImage(moteGlow, mx - small / 2, my - small / 2, small, small);
      }

      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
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
      try { build(); } catch (e) { fail(e); return; }
      if (reduced) stillFrame();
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
    if (reduced) stillFrame(); else updateRunning();

    return {
      destroy: function () {
        dead = true;
        if (raf) { cancelAnimationFrame(raf); raf = 0; }
        if (ro) ro.disconnect(); else window.removeEventListener('resize', onResize);
        if (io) io.disconnect();
        document.removeEventListener('visibilitychange', onVisibility);
        window.removeEventListener('pointermove', onPointer);
        if (canvas.parentNode) canvas.parentNode.removeChild(canvas);
        if (madeRelative) el.style.position = '';
      }
    };
  }

  PD.sky = { mount: mount };
})();
