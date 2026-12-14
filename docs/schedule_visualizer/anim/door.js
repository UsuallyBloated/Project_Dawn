/* Project Dawn schedule: the door at the end of the road.
   A canvas scene for the timeline's last column: a stone archway in a dark wall, a
   heavy shut door with dawn light leaking round its edges, two wall torches, embers
   and dust motes. Hover eases it ajar; knock() plays an arrival (three knocks, the
   door swings wide, then shuts). Plain JS, no libraries.
   Usage: var d = PD.door.mount(el, {title, sub, note}); d.knock(); d.setOpen(true); d.destroy(); */
(function () {
  'use strict';
  window.PD = window.PD || {};

  // ---- tuning -------------------------------------------------------------
  var MAX_DPR = 2;
  var HOVER_DEG = 16;          // how far the door eases open on hover / setOpen(true)
  var KNOCK_DEG = 74;          // how far it swings on a knock
  var KNOCK_TIMES = [0, 0.22, 0.44];
  var OPEN_AT = 0.8;           // s into a knock: the door swings
  var CLOSE_AT = 2.3;          // s: it starts to shut (about 1.5 s open)
  var KNOCK_END = 3.8;
  var MAX_PARTS = 150;
  var PI = Math.PI;

  var warned = false;
  function warn(e) {
    if (warned) return;
    warned = true;
    try { console.warn('PD.door stopped:', e); } catch (_) { /* nothing */ }
  }
  function noop() {}
  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function rngOf(seed) {
    var a = seed | 0;
    return function () {
      a = (a + 0x6D2B79F5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function hash1(n) { var s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s); }
  function noise(x) {
    var i = Math.floor(x), f = x - i;
    f = f * f * (3 - 2 * f);
    return hash1(i) * (1 - f) + hash1(i + 1) * f;
  }
  function mkCanvas(w, h) {
    var c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(w));
    c.height = Math.max(1, Math.round(h));
    return c;
  }
  function radial(size, stops) {
    var c = mkCanvas(size, size), g = c.getContext('2d'), r = size / 2;
    var gr = g.createRadialGradient(r, r, 0, r, r, r);
    for (var i = 0; i < stops.length; i++) gr.addColorStop(stops[i][0], stops[i][1]);
    g.fillStyle = gr;
    g.fillRect(0, 0, size, size);
    return c;
  }

  var SPR = null;
  function sprites() {
    if (SPR) return SPR;
    SPR = {
      warm: radial(128, [[0, 'rgba(255,170,90,1)'], [0.25, 'rgba(255,120,50,.55)'], [0.6, 'rgba(200,70,30,.15)'], [1, 'rgba(160,50,20,0)']]),
      dawn: radial(128, [[0, 'rgba(255,232,205,1)'], [0.3, 'rgba(255,190,140,.5)'], [0.7, 'rgba(255,138,107,.12)'], [1, 'rgba(255,138,107,0)']]),
      ember: radial(32, [[0, 'rgba(255,250,220,1)'], [0.3, 'rgba(255,190,90,.9)'], [1, 'rgba(255,90,30,0)']]),
      mote: radial(32, [[0, 'rgba(255,242,224,1)'], [0.4, 'rgba(255,217,184,.5)'], [1, 'rgba(255,217,184,0)']]),
      dust: radial(32, [[0, 'rgba(196,176,156,.9)'], [1, 'rgba(150,130,115,0)']])
    };
    return SPR;
  }

  function mount(el, opts) {
    var S = sprites();
    var reduced = !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);

    // ---- DOM ----------------------------------------------------------------
    el.textContent = '';
    var root = document.createElement('div');
    root.style.cssText = 'flex:1 1 auto;align-self:stretch;width:100%;display:flex;flex-direction:column;align-items:stretch;min-height:0;';
    var scene = document.createElement('div');
    scene.style.cssText = 'position:relative;flex:1 1 auto;min-height:260px;width:100%;';
    var cv = document.createElement('canvas');
    cv.setAttribute('aria-hidden', 'true');
    cv.style.cssText = 'position:absolute;left:0;top:0;width:100%;height:100%;display:block;';
    scene.appendChild(cv);
    var textBox = document.createElement('div');
    textBox.style.cssText = 'flex:0 0 auto;display:flex;flex-direction:column;align-items:center;gap:4px;padding-top:8px;text-align:center;';
    function line(tag, txt, css) {
      if (txt == null || txt === '') return;
      var n = document.createElement(tag);
      n.textContent = String(txt);
      n.style.cssText = css;
      textBox.appendChild(n);
    }
    line('b', opts.title || 'The door', 'display:block;font:700 17px Cinzel,Georgia,serif;color:#ffb38a;line-height:1.2;');
    line('span', opts.sub, 'display:block;font-size:13px;color:#f3d6c4;line-height:1.35;');
    line('span', opts.note, 'display:block;font-size:13px;color:#a3b5b0;line-height:1.35;');
    root.appendChild(scene);
    root.appendChild(textBox);
    el.appendChild(root);

    var ctx = cv.getContext('2d');
    if (!ctx) throw new Error('no 2d context');

    // ---- state --------------------------------------------------------------
    var W = 0, H = 0, dpr = 1, u = 1, cx = 0, fy = 0, cy = 0, wallTop = 0, hasSky = false;
    var bgC = null, leafC = null, leafDark = null, dawnC = null, crackC = null, raysC = null;
    var stars = [];
    var dead = false, raf = 0, last = 0, visible = true, hover = false, forced = false;
    var t = 0, ang = 0, kT = -1, kFired = [false, false, false], burstFired = false;
    var pulse = 0, jolt = 0, flash = 0;
    var parts = [], emberAcc = [0, 0], motes = [];
    var R0 = rngOf(911);
    for (var mi = 0; mi < 24; mi++) {
      motes.push({ x: -26 + R0() * 56, y: -72 + R0() * 84, ph: R0() * 100, s: 0.6 + R0() * 0.8 });
    }

    function fail(e) {
      dead = true;
      if (raf) { try { cancelAnimationFrame(raf); } catch (_) { /* nothing */ } raf = 0; }
      warn(e);
    }

    function layer(w, h) {
      var c = mkCanvas(w * dpr, h * dpr), g = c.getContext('2d');
      g.setTransform(dpr, 0, 0, dpr, 0, 0);
      return [c, g];
    }
    function doorway(g) {
      var r = 20 * u;
      g.beginPath();
      g.moveTo(cx - r, fy);
      g.lineTo(cx - r, cy);
      g.arc(cx, cy, r, PI, 2 * PI);
      g.lineTo(cx + r, fy);
      g.closePath();
    }

    // ---- static layers (rebuilt on resize) ----------------------------------
    function buildBg() {
      var L = layer(W, H), c = L[0], g = L[1], R = rngOf(7349), i, s, y, x;
      var wt = hasSky ? wallTop : 0;

      if (hasSky) {
        var gs = g.createLinearGradient(0, 0, 0, wallTop);
        gs.addColorStop(0, '#0b1716');
        gs.addColorStop(0.65, '#151a1a');
        gs.addColorStop(1, '#3d2520');
        g.fillStyle = gs;
        g.fillRect(0, 0, W, wallTop + 1);
        g.globalCompositeOperation = 'lighter';
        g.globalAlpha = 0.28;
        g.drawImage(S.dawn, cx - 80 * u, wallTop - 34 * u, 160 * u, 60 * u);
        g.globalAlpha = 1;
        g.globalCompositeOperation = 'source-over';
      }

      // the wall and its block courses
      var gw = g.createLinearGradient(0, wt, 0, fy);
      gw.addColorStop(0, '#0c1312');
      gw.addColorStop(0.55, '#161716');
      gw.addColorStop(1, '#2b1c17');
      g.fillStyle = gw;
      g.fillRect(0, wt, W, fy - wt);
      var rowH = 7 * u, row = 0, tones = ['58,52,48', '77,69,64', '43,28,23'];
      for (y = fy; y > wt; y -= rowH, row++) {
        var top = Math.max(wt, y - rowH);
        var near = clamp(1 - (fy - y) / (120 * u), 0.2, 1);
        x = -(R() * 14 + (row % 2) * 6) * u;
        while (x < W) {
          var bw = (12 + R() * 9) * u;
          g.fillStyle = 'rgba(' + tones[(R() * 3) | 0] + ',' + ((0.08 + R() * 0.14) * near).toFixed(3) + ')';
          g.fillRect(x + 0.4 * u, top + 0.4 * u, bw - 0.8 * u, y - top - 0.8 * u);
          g.fillStyle = 'rgba(0,0,0,' + (0.45 * near + 0.1).toFixed(3) + ')';
          g.fillRect(x, top, 0.55 * u, y - top);
          if (R() < 0.12) { // a chip
            g.fillStyle = 'rgba(0,0,0,' + (0.25 * near).toFixed(3) + ')';
            g.fillRect(x + R() * bw * 0.7, top + R() * (y - top) * 0.6, (1 + R() * 2) * u, (0.6 + R()) * u);
          }
          x += bw;
        }
        g.fillStyle = 'rgba(0,0,0,' + (0.45 * near + 0.1).toFixed(3) + ')';
        g.fillRect(0, y - 0.3 * u, W, 0.6 * u);
        g.fillStyle = 'rgba(255,215,180,' + (0.05 * near).toFixed(3) + ')';
        g.fillRect(0, y + 0.3 * u, W, 0.35 * u);
      }

      if (hasSky) { // battlements against the sky
        g.fillStyle = '#121010';
        g.fillRect(0, wallTop - 0.5 * u, W, 2.5 * u);
        for (x = -((R() * 6) | 0) * u; x < W; x += 14 * u) {
          g.fillRect(x, wallTop - 6 * u, 8 * u, 6 * u);
          g.fillStyle = 'rgba(255,160,120,.22)';
          g.fillRect(x, wallTop - 6 * u, 8 * u, 0.5 * u);
          g.fillStyle = '#121010';
        }
        g.fillStyle = 'rgba(255,160,120,.16)';
        g.fillRect(0, wallTop - 0.5 * u, W, 0.4 * u);
      }

      // jambs
      for (s = -1; s <= 1; s += 2) {
        var x0 = s < 0 ? cx - 28 * u : cx + 20 * u;
        y = fy;
        i = 0;
        while (y > cy + 0.01) {
          var bh = Math.min((i % 2 ? 10 : 8.5) * u + R() * 2 * u, y - cy);
          var gj = g.createLinearGradient(x0, 0, x0 + 8 * u, 0);
          gj.addColorStop(0, s < 0 ? '#3a3430' : '#4d4540');
          gj.addColorStop(1, s < 0 ? '#4d4540' : '#3a3430');
          g.fillStyle = gj;
          g.fillRect(x0, y - bh, 8 * u, bh);
          g.fillStyle = 'rgba(' + tones[(R() * 3) | 0] + ',' + (0.15 + R() * 0.2).toFixed(3) + ')';
          g.fillRect(x0, y - bh, 8 * u, bh);
          g.fillStyle = 'rgba(255,220,190,.10)';
          g.fillRect(x0, y - bh, 8 * u, 0.45 * u);
          g.fillStyle = 'rgba(0,0,0,.6)';
          g.fillRect(x0, y - 0.3 * u, 8 * u, 0.6 * u);
          g.fillStyle = '#1b1411'; // the reveal, in shadow
          g.fillRect(s < 0 ? x0 + 6.8 * u : x0, y - bh, 1.2 * u, bh);
          y -= bh;
          i++;
        }
        g.fillStyle = 'rgba(0,0,0,.5)';
        g.fillRect(s < 0 ? x0 : x0 + 7.6 * u, cy, 0.4 * u, fy - cy);
      }

      // voussoirs and keystone
      var rIn = 20 * u, n = 9;
      for (i = 0; i < n; i++) {
        var a0 = PI + i * PI / n, a1 = a0 + PI / n, rOut = (i === 4 ? 31 : 28) * u;
        g.beginPath();
        g.arc(cx, cy, rOut, a0, a1);
        g.arc(cx, cy, rIn, a1, a0, true);
        g.closePath();
        g.fillStyle = i === 4 ? '#574e47' : '#4a423c';
        g.fill();
        g.fillStyle = 'rgba(' + tones[(R() * 3) | 0] + ',' + (0.15 + R() * 0.25).toFixed(3) + ')';
        g.fill();
        g.lineWidth = 0.6 * u;
        g.strokeStyle = 'rgba(0,0,0,.6)';
        g.stroke();
        g.beginPath();
        g.arc(cx, cy, rOut - 0.3 * u, a0 + 0.02, a1 - 0.02);
        g.strokeStyle = 'rgba(255,220,190,.12)';
        g.stroke();
      }
      g.beginPath(); // intrados reveal
      g.arc(cx, cy, rIn + 1.2 * u, PI, 2 * PI);
      g.arc(cx, cy, rIn, 2 * PI, PI, true);
      g.closePath();
      g.fillStyle = '#1b1411';
      g.fill();

      // an hourglass carved in the keystone: the date is paused
      var hx = cx, hy = cy - 25.6 * u, hw = 1.7 * u, hh = 2.6 * u;
      function glass(ox, oy, col) {
        g.beginPath();
        g.moveTo(hx - hw + ox, hy - hh + oy); g.lineTo(hx + hw + ox, hy - hh + oy);
        g.lineTo(hx + ox, hy + oy); g.lineTo(hx + hw + ox, hy + hh + oy);
        g.lineTo(hx - hw + ox, hy + hh + oy); g.lineTo(hx + ox, hy + oy);
        g.closePath();
        g.strokeStyle = col;
        g.stroke();
      }
      g.lineWidth = 0.45 * u;
      glass(0.25 * u, 0.3 * u, 'rgba(255,220,190,.16)');
      glass(0, 0, 'rgba(10,6,4,.7)');
      g.fillStyle = 'rgba(10,6,4,.55)';
      g.beginPath();
      g.moveTo(hx - hw * 0.6, hy + hh); g.lineTo(hx + hw * 0.6, hy + hh); g.lineTo(hx, hy + hh * 0.45);
      g.closePath();
      g.fill();
      g.fillRect(hx - hw - 0.4 * u, hy - hh - 0.6 * u, hw * 2 + 0.8 * u, 0.5 * u);
      g.fillRect(hx - hw - 0.4 * u, hy + hh + 0.1 * u, hw * 2 + 0.8 * u, 0.5 * u);

      // torch brackets and shafts (the cups are drawn per frame, over the flame base)
      for (s = -1; s <= 1; s += 2) {
        var tx = cx + s * 39 * u, by = fy - 52 * u;
        g.fillStyle = '#1d1d21';
        g.fillRect(tx - 2.2 * u, by - 3.5 * u, 4.4 * u, 7 * u);
        g.fillStyle = 'rgba(255,200,150,.18)';
        g.fillRect(tx - 2.2 * u, by - 3.5 * u, 4.4 * u, 0.5 * u);
        g.beginPath();
        g.moveTo(tx - 1.0 * u, fy - 59 * u); g.lineTo(tx + 1.0 * u, fy - 59 * u);
        g.lineTo(tx + 0.6 * u, fy - 46 * u); g.lineTo(tx - 0.6 * u, fy - 46 * u);
        g.closePath();
        g.fillStyle = '#4a2f1e';
        g.fill();
        g.fillStyle = 'rgba(255,170,100,.18)';
        g.fillRect(tx - s * 0.9 * u - 0.15 * u, fy - 59 * u, 0.3 * u, 13 * u);
        g.fillStyle = '#2a2a2e';
        g.fillRect(tx - 1.4 * u, by - 0.8 * u, 2.8 * u, 1.6 * u);
      }

      // the floor: a landing and two steps down toward us
      var gl = g.createLinearGradient(0, fy, 0, fy + 3.5 * u);
      gl.addColorStop(0, '#4d4540'); gl.addColorStop(1, '#3a3430');
      g.fillStyle = gl;
      g.fillRect(0, fy, W, 3.5 * u);
      g.fillStyle = 'rgba(106,94,86,.6)';
      g.fillRect(cx - 23 * u, fy, 46 * u, 1.1 * u);
      var gf = g.createLinearGradient(0, fy + 3.5 * u, 0, fy + 10 * u);
      gf.addColorStop(0, '#241c18'); gf.addColorStop(1, '#1a1411');
      g.fillStyle = gf;
      g.fillRect(0, fy + 3.5 * u, W, 6.5 * u);
      g.fillStyle = 'rgba(255,210,170,.14)';
      g.fillRect(0, fy + 3.5 * u, W, 0.5 * u);
      var gt = g.createLinearGradient(0, fy + 10 * u, 0, fy + 12.5 * u);
      gt.addColorStop(0, '#3a3430'); gt.addColorStop(1, '#2b2420');
      g.fillStyle = gt;
      g.fillRect(0, fy + 10 * u, W, 2.5 * u);
      g.fillStyle = 'rgba(255,210,170,.10)';
      g.fillRect(0, fy + 10 * u, W, 0.4 * u);
      var gf2 = g.createLinearGradient(0, fy + 12.5 * u, 0, fy + 19 * u);
      gf2.addColorStop(0, '#1b1512'); gf2.addColorStop(1, '#130e0c');
      g.fillStyle = gf2;
      g.fillRect(0, fy + 12.5 * u, W, 6.5 * u);
      g.fillStyle = '#100c0a';
      g.fillRect(0, fy + 19 * u, W, H - fy - 19 * u);
      g.fillStyle = 'rgba(0,0,0,.45)';
      for (i = 0; i < 2; i++) {
        var ty = i ? fy + 10 * u : fy, th = i ? 2.5 * u : 3.5 * u;
        for (x = (R() * 10 - 10) * u; x < W; x += (10 + R() * 9) * u) g.fillRect(x, ty, 0.5 * u, th);
      }

      // vignette at the sides
      var gv = g.createLinearGradient(0, 0, W, 0);
      gv.addColorStop(0, 'rgba(0,0,0,.5)'); gv.addColorStop(0.22, 'rgba(0,0,0,0)');
      gv.addColorStop(0.78, 'rgba(0,0,0,0)'); gv.addColorStop(1, 'rgba(0,0,0,.5)');
      g.fillStyle = gv;
      g.fillRect(0, 0, W, H);

      // soften the canvas edges into the column behind it
      g.globalCompositeOperation = 'destination-out';
      var fb = g.createLinearGradient(0, fy + 15 * u, 0, H);
      fb.addColorStop(0, 'rgba(0,0,0,0)'); fb.addColorStop(1, 'rgba(0,0,0,1)');
      g.fillStyle = fb;
      g.fillRect(0, fy + 15 * u, W, H - fy - 15 * u);
      var ft = g.createLinearGradient(0, 0, 0, 22);
      ft.addColorStop(0, 'rgba(0,0,0,1)'); ft.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = ft;
      g.fillRect(0, 0, W, 22);
      var fs = g.createLinearGradient(0, 0, W, 0);
      var e = Math.min(0.08, 6 / Math.max(1, W));
      fs.addColorStop(0, 'rgba(0,0,0,1)'); fs.addColorStop(e, 'rgba(0,0,0,0)');
      fs.addColorStop(1 - e, 'rgba(0,0,0,0)'); fs.addColorStop(1, 'rgba(0,0,0,1)');
      g.fillStyle = fs;
      g.fillRect(0, 0, W, H);
      g.globalCompositeOperation = 'source-over';
      bgC = c;
    }

    function buildLeaf() {
      var lw = 40 * u, lh = 78 * u, L = layer(lw, lh), c = L[0], g = L[1], R = rngOf(2207), i, k;
      var ins = 0.7 * u, r = 20 * u - ins, bot = lh - 0.8 * u;
      function leafPath() {
        g.beginPath();
        g.moveTo(ins, bot);
        g.lineTo(ins, 20 * u);
        g.arc(20 * u, 20 * u, r, PI, 2 * PI);
        g.lineTo(lw - ins, bot);
        g.closePath();
      }
      g.save();
      leafPath();
      g.clip();
      var cols = ['#4b2f1d', '#56371f', '#4f321c', '#5a3a22', '#4a2e1b'];
      for (i = 0; i < 5; i++) {
        var px = i * 8 * u;
        g.fillStyle = cols[i];
        g.fillRect(px, 0, 8 * u, lh);
        g.lineWidth = 0.3 * u;
        g.strokeStyle = 'rgba(25,12,6,.38)';
        for (k = 0; k < 4; k++) {
          var gx = px + (1 + R() * 6) * u;
          g.beginPath();
          g.moveTo(gx, 0);
          for (var yy = 0; yy < lh; yy += 8 * u) {
            g.quadraticCurveTo(gx + (R() - 0.5) * 1.4 * u, yy + 4 * u, gx + (R() - 0.5) * 0.8 * u, yy + 8 * u);
          }
          g.stroke();
        }
        if (R() < 0.6) { // a knot
          g.beginPath();
          g.ellipse(px + (2 + R() * 4) * u, (20 + R() * 50) * u, 0.9 * u, 1.6 * u, 0, 0, 2 * PI);
          g.fillStyle = 'rgba(30,15,8,.5)';
          g.fill();
        }
        g.fillStyle = 'rgba(0,0,0,.6)';
        g.fillRect(px - 0.3 * u, 0, 0.6 * u, lh);
        g.fillStyle = 'rgba(255,200,150,.07)';
        g.fillRect(px + 0.3 * u, 0, 0.4 * u, lh);
      }
      var gv = g.createLinearGradient(0, 0, 0, lh);
      gv.addColorStop(0, 'rgba(0,0,0,.5)'); gv.addColorStop(0.5, 'rgba(0,0,0,.12)');
      gv.addColorStop(0.92, 'rgba(0,0,0,0)'); gv.addColorStop(1, 'rgba(255,170,110,.10)');
      g.fillStyle = gv;
      g.fillRect(0, 0, lw, lh);
      var gh = g.createLinearGradient(0, 0, lw, 0);
      gh.addColorStop(0, 'rgba(255,140,60,.14)'); gh.addColorStop(0.3, 'rgba(255,140,60,0)');
      gh.addColorStop(0.7, 'rgba(255,140,60,0)'); gh.addColorStop(1, 'rgba(255,140,60,.14)');
      g.fillStyle = gh;
      g.fillRect(0, 0, lw, lh);
      // iron bands and rivets
      var bands = [26 * u, 60 * u];
      for (i = 0; i < 2; i++) {
        var by = bands[i];
        var gb = g.createLinearGradient(0, by, 0, by + 3.2 * u);
        gb.addColorStop(0, '#5a585c'); gb.addColorStop(0.35, '#2e2e33'); gb.addColorStop(1, '#18181b');
        g.fillStyle = gb;
        g.fillRect(0, by, lw, 3.2 * u);
        g.fillStyle = 'rgba(0,0,0,.45)';
        g.fillRect(0, by + 3.2 * u, lw, 0.6 * u);
        for (var rx = 4 * u; rx < lw; rx += 8 * u) {
          g.beginPath();
          g.arc(rx + 0.15 * u, by + 1.75 * u, 0.6 * u, 0, 2 * PI);
          g.fillStyle = 'rgba(0,0,0,.6)';
          g.fill();
          g.beginPath();
          g.arc(rx, by + 1.6 * u, 0.55 * u, 0, 2 * PI);
          g.fillStyle = '#7a7478';
          g.fill();
        }
      }
      // the ring handle, by the free edge
      var hx = 31 * u, hy = 43 * u;
      g.beginPath();
      g.arc(hx, hy, 2.2 * u, 0, 2 * PI);
      g.fillStyle = '#232327';
      g.fill();
      g.fillStyle = 'rgba(255,200,150,.18)';
      g.fillRect(hx - 1.2 * u, hy - 1.9 * u, 2.4 * u, 0.4 * u);
      g.lineWidth = 0.9 * u;
      g.beginPath();
      g.ellipse(hx + 0.2 * u, hy + 3.3 * u, 2.3 * u, 2.8 * u, 0, 0, 2 * PI);
      g.strokeStyle = 'rgba(0,0,0,.55)';
      g.stroke();
      g.beginPath();
      g.ellipse(hx, hy + 3.0 * u, 2.3 * u, 2.8 * u, 0, 0, 2 * PI);
      g.strokeStyle = '#4c4a4e';
      g.stroke();
      g.beginPath();
      g.ellipse(hx, hy + 3.0 * u, 2.3 * u, 2.8 * u, 0, PI * 0.9, PI * 1.6);
      g.lineWidth = 0.4 * u;
      g.strokeStyle = 'rgba(255,200,150,.35)';
      g.stroke();
      g.restore();
      leafPath();
      g.lineWidth = 1.2 * u;
      g.strokeStyle = 'rgba(20,10,5,.75)';
      g.stroke();
      leafC = c;

      var d = mkCanvas(c.width, c.height), dg = d.getContext('2d');
      dg.drawImage(c, 0, 0);
      dg.globalCompositeOperation = 'source-in';
      dg.fillStyle = '#000';
      dg.fillRect(0, 0, d.width, d.height);
      leafDark = d;
    }

    function buildDawn() {
      var L = layer(W, H), g = L[1];
      g.save();
      doorway(g);
      g.clip();
      var gd = g.createLinearGradient(0, cy - 20 * u, 0, fy);
      gd.addColorStop(0, '#ff8a6b'); gd.addColorStop(0.5, '#ffb38a');
      gd.addColorStop(0.82, '#ffd9b8'); gd.addColorStop(1, '#fff3e2');
      g.fillStyle = gd;
      g.fillRect(cx - 21 * u, cy - 21 * u, 42 * u, fy - cy + 22 * u);
      g.globalCompositeOperation = 'lighter';
      g.globalAlpha = 0.9;
      g.drawImage(S.dawn, cx + 5 * u - 16 * u, fy - 10 * u - 16 * u, 32 * u, 32 * u);
      g.globalAlpha = 1;
      g.globalCompositeOperation = 'source-over';
      g.beginPath();
      g.arc(cx + 5 * u, fy - 9 * u, 2.4 * u, 0, 2 * PI);
      g.fillStyle = '#fff8ee';
      g.fill();
      function hills(y0, amp, col, seed) {
        var R = rngOf(seed);
        g.beginPath();
        g.moveTo(cx - 21 * u, fy + 1);
        g.lineTo(cx - 21 * u, y0);
        for (var x = -21; x <= 21; x += 6) {
          g.quadraticCurveTo(cx + (x + 3) * u, y0 - R() * amp * u, cx + (x + 6) * u, y0 + (R() - 0.5) * amp * 0.5 * u);
        }
        g.lineTo(cx + 21 * u, fy + 1);
        g.closePath();
        g.fillStyle = col;
        g.fill();
      }
      hills(fy - 7 * u, 4, 'rgba(176,96,78,.75)', 31);
      hills(fy - 3 * u, 3, 'rgba(110,62,50,.85)', 57);
      g.restore();
      dawnC = L[0];
    }

    function buildCrack() {
      var L = layer(W, H), g = L[1];
      g.globalCompositeOperation = 'lighter';
      var strokes = [[7, 'rgba(255,138,107,.05)'], [4, 'rgba(255,179,138,.09)'], [2, 'rgba(255,217,184,.22)'], [0.9, 'rgba(255,233,214,.6)'], [0.4, 'rgba(255,246,234,.9)']];
      for (var i = 0; i < strokes.length; i++) {
        doorway(g);
        g.lineWidth = strokes[i][0] * u;
        g.strokeStyle = strokes[i][1];
        g.stroke();
      }
      g.fillStyle = 'rgba(255,241,222,.9)';
      g.fillRect(cx - 19 * u, fy - 0.9 * u, 38 * u, 0.9 * u);
      g.globalAlpha = 0.6;
      g.drawImage(S.dawn, cx - 26 * u, fy + 1.5 * u - 3.5 * u, 52 * u, 7 * u);
      g.globalAlpha = 1;
      crackC = L[0];
    }

    function buildRays() {
      var L = layer(W, H), g = L[1], R = rngOf(4421);
      g.globalCompositeOperation = 'lighter';
      var ox = cx + 6 * u, oy = fy - 28 * u, len = 100 * u;
      var gr = g.createRadialGradient(ox, oy, 0, ox, oy, len);
      gr.addColorStop(0, 'rgba(255,228,195,.55)');
      gr.addColorStop(0.35, 'rgba(255,190,140,.22)');
      gr.addColorStop(1, 'rgba(255,160,110,0)');
      g.fillStyle = gr;
      for (var i = 0; i < 11; i++) {
        var a = -0.15 * PI + (i + 0.3 + R() * 0.4) / 11 * 1.3 * PI;
        var w = 0.025 + R() * 0.055;
        g.beginPath();
        g.moveTo(ox, oy);
        g.lineTo(ox + Math.cos(a - w) * len, oy + Math.sin(a - w) * len);
        g.lineTo(ox + Math.cos(a + w) * len, oy + Math.sin(a + w) * len);
        g.closePath();
        g.fill();
      }
      g.globalAlpha = 0.5;
      g.drawImage(S.dawn, ox - 40 * u, oy - 40 * u, 80 * u, 80 * u);
      g.globalAlpha = 0.75;
      g.drawImage(S.dawn, cx + 4 * u - 46 * u, fy + 8 * u - 10 * u, 92 * u, 20 * u);
      g.globalAlpha = 1;
      raysC = L[0];
    }

    function layout(w, h) {
      if (w < 20 || h < 40) return false;
      W = w; H = h;
      dpr = Math.min(MAX_DPR, window.devicePixelRatio || 1);
      cv.width = Math.max(1, Math.round(W * dpr));
      cv.height = Math.max(1, Math.round(H * dpr));
      u = Math.min(W / 100, H / 128);
      cx = W / 2;
      fy = H - 24 * u;
      cy = fy - 58 * u;
      wallTop = fy - 150 * u;
      hasSky = wallTop > 40;
      buildBg();
      buildLeaf();
      buildDawn();
      buildCrack();
      buildRays();
      stars = [];
      if (hasSky) {
        var R = rngOf(1717), count = Math.min(40, Math.round(W * wallTop / 700));
        for (var i = 0; i < count; i++) {
          stars.push({ x: R() * W, y: 6 + R() * (wallTop - 14), ph: R() * 10, s: 0.6 + R() * 0.9 });
        }
      }
      return true;
    }

    // ---- per frame ----------------------------------------------------------
    function flick(i) {
      if (reduced) return 0.9;
      return 0.8 + 0.2 * noise(t * 6.5 + i * 37.1) + 0.1 * (noise(t * 17 + i * 11.3) - 0.5);
    }
    function spr(img, x, y, rx, ry, a) {
      if (a <= 0.003) return;
      ctx.globalAlpha = a > 1 ? 1 : a;
      ctx.drawImage(img, x - rx, y - ry, rx * 2, ry * 2);
    }
    function full(img, a) {
      if (a <= 0.003) return;
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      while (a > 0.003) {
        ctx.globalAlpha = a > 1 ? 1 : a;
        ctx.drawImage(img, 0, 0);
        a -= 1;
      }
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }
    function teardrop(x, y, r, h, sway) {
      ctx.beginPath();
      ctx.moveTo(x + sway, y - h);
      ctx.bezierCurveTo(x + sway * 0.4 + r * 0.55, y - h * 0.55, x + r * 1.05, y - r * 0.9, x + r, y);
      ctx.arc(x, y, r, 0, PI, false);
      ctx.bezierCurveTo(x - r * 1.05, y - r * 0.9, x + sway * 0.4 - r * 0.55, y - h * 0.55, x + sway, y - h);
      ctx.fill();
    }
    var FLAME = [[3.0, 12, '#d9401a', 0.85], [2.4, 9.5, '#ff7f22', 0.95], [1.7, 6.8, '#ffc23f', 1], [0.95, 4, '#fff2cf', 1]];
    function flame(x, y, f, seed) {
      for (var L = 0; L < FLAME.length; L++) {
        var p = FLAME[L];
        var n1 = reduced ? 0.5 : noise(t * (6 + L * 1.7) + seed + L * 13);
        var n2 = reduced ? 0.5 : noise(t * (3 + L) + seed * 2 + L * 7);
        var h = p[1] * u * (0.8 + 0.4 * n1) * f;
        var sway = (n2 - 0.5) * p[0] * u * 2.2 * (1 - L * 0.15);
        ctx.globalAlpha = p[3];
        ctx.fillStyle = p[2];
        teardrop(x, y - L * 0.4 * u, p[0] * u, h, sway);
      }
    }
    function cup(x) {
      ctx.globalAlpha = 1;
      ctx.beginPath();
      ctx.moveTo(x - 3.2 * u, fy - 61 * u); ctx.lineTo(x + 3.2 * u, fy - 61 * u);
      ctx.lineTo(x + 1.6 * u, fy - 57.5 * u); ctx.lineTo(x - 1.6 * u, fy - 57.5 * u);
      ctx.closePath();
      ctx.fillStyle = '#26262a';
      ctx.fill();
      ctx.fillStyle = '#6a5e56';
      ctx.fillRect(x - 3.2 * u, fy - 61.4 * u, 6.4 * u, 0.7 * u);
    }
    function leafSlices(img, alpha, a, jx) {
      var lw = 40 * u, lh = 78 * u, lx = cx - 20 * u + jx, ly = fy - 78 * u;
      ctx.globalAlpha = alpha;
      if (a < 0.004) {
        ctx.drawImage(img, lx, ly, lw, lh);
        return;
      }
      var c = Math.cos(a), s = Math.sin(a), hz = fy - 36 * u, N = 22, sw = img.width / N;
      for (var i = 0; i < N; i++) {
        var u0 = i / N, k = 1 - 0.22 * s * (u0 + 0.5 / N);
        var top = hz + (ly - hz) * k;
        ctx.drawImage(img, i * sw, 0, sw, img.height, lx + lw * u0 * c, top, lw * c / N + 0.5, lh * k);
      }
    }

    function draw() {
      if (!bgC) return;
      var op = clamp(Math.sin(ang * PI / 180) / Math.sin(KNOCK_DEG * PI / 180), 0, 1);
      var breath = reduced ? 0.5 : 0.5 + 0.5 * Math.sin(t * 1.25);
      var fl = [flick(0), flick(1)];
      var i, p, x, y;

      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      ctx.clearRect(0, 0, cv.width, cv.height);
      ctx.drawImage(bgC, 0, 0);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

      ctx.globalCompositeOperation = 'lighter';
      for (i = 0; i < stars.length; i++) {
        var st = stars[i];
        var sa = (0.35 + 0.3 * Math.sin(t * 1.4 + st.ph * 3)) * (1 - 0.7 * st.y / wallTop);
        spr(S.mote, st.x, st.y, st.s * 1.6, st.s * 1.6, sa);
      }
      // torch light on wall and floor
      for (i = 0; i < 2; i++) {
        var sg = i ? 1 : -1, tx = cx + sg * 39 * u, f = fl[i];
        spr(S.warm, tx, fy - 64 * u, 36 * u, 36 * u, 0.24 * f);
        spr(S.warm, tx - sg * 3 * u, fy + 5 * u, 32 * u, 6.5 * u, 0.32 * f);
      }
      // light under and round the door
      spr(S.dawn, cx + 2 * u, fy + 2 * u, (26 + 22 * op) * u, (4.5 + 6 * op) * u, 0.35 + 0.2 * breath + 0.7 * op + 0.5 * pulse);
      spr(S.dawn, cx + 4 * u, cy + 4 * u, 70 * u, 70 * u, op * 0.28 + flash * 0.45);

      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      ctx.drawImage(dawnC, 0, 0, W, H);

      // the leaf, hinged on the left, swinging inward
      var a = ang * PI / 180;
      leafSlices(leafC, 1, a, jolt);
      if (a > 0.004) {
        var s = Math.sin(a), c = Math.cos(a);
        leafSlices(leafDark, 0.45 * s, a, jolt);
        var k1 = 1 - 0.22 * s, hz = fy - 36 * u;
        var xe = cx - 20 * u + jolt + 40 * u * c;
        var topE = hz + (cy - hz) * k1, botE = hz + (fy - 0.8 * u - hz) * k1, tw = 1.8 * u * s;
        ctx.globalAlpha = 1;
        ctx.fillStyle = '#2e1c11';
        ctx.fillRect(xe, topE, tw, botE - topE);
        ctx.globalCompositeOperation = 'lighter';
        ctx.globalAlpha = 0.6 * op + 0.15;
        ctx.fillStyle = '#ffd6aa';
        ctx.fillRect(xe + tw, topE, 0.6 * u, botE - topE);
      }

      ctx.globalCompositeOperation = 'lighter';
      var glow = (0.55 + 0.22 * Math.sin(t * 1.25) + 0.12 * (reduced ? 0 : noise(t * 0.6 + 5) - 0.5)) * (1 - 0.35 * op) + pulse;
      full(crackC, glow);
      full(raysC, clamp(op * 1.15 + flash * 0.6, 0, 1.3) * (reduced ? 1 : 0.88 + 0.12 * noise(t * 0.9 + 21)));

      // torches
      ctx.globalCompositeOperation = 'source-over';
      for (i = 0; i < 2; i++) {
        x = cx + (i ? 1 : -1) * 39 * u;
        flame(x, fy - 60.5 * u, fl[i], i * 53.7 + 3);
        cup(x);
      }
      ctx.globalCompositeOperation = 'lighter';
      for (i = 0; i < 2; i++) {
        x = cx + (i ? 1 : -1) * 39 * u;
        spr(S.warm, x, fy - 66 * u, 10 * u * fl[i], 13 * u * fl[i], 0.6 * fl[i]);
      }

      // particles: embers and burst motes add light; dust does not
      for (i = 0; i < parts.length; i++) {
        p = parts[i];
        if (p.k === 2) continue;
        var lf = p.l / p.m, sz = p.s * u * (0.5 + 0.5 * lf);
        spr(p.k === 0 ? S.ember : S.mote, cx + p.x * u, fy + p.y * u, sz, sz, (p.k === 0 ? 0.95 : 0.85) * lf);
      }
      var light = 0.12 + 0.1 * breath + 0.85 * op + 0.35 * pulse + 0.5 * flash;
      for (i = 0; i < motes.length; i++) {
        var m = motes[i];
        var d = Math.sqrt((m.x - 5) * (m.x - 5) + (m.y + 28) * (m.y + 28) * 0.64);
        var prox = clamp(1 - d / 55, 0, 1);
        var tw2 = 0.55 + 0.45 * Math.sin(t * 1.7 + m.ph * 3);
        var ms = m.s * u * (1 + op * 0.5);
        spr(S.mote, cx + m.x * u, fy + m.y * u, ms, ms, light * tw2 * prox * 0.8);
      }
      ctx.globalCompositeOperation = 'source-over';
      for (i = 0; i < parts.length; i++) {
        p = parts[i];
        if (p.k !== 2) continue;
        y = p.s * u;
        spr(S.dust, cx + p.x * u, fy + p.y * u, y, y, 0.7 * (p.l / p.m));
      }
      ctx.globalAlpha = 1;
    }

    function spawn(k, x, y, vx, vy, life, size) {
      if (parts.length >= MAX_PARTS) return;
      parts.push({ k: k, x: x, y: y, vx: vx, vy: vy, l: life, m: life, s: size, sd: Math.random() * 100 });
    }
    function puff() {
      var r = Math.random;
      for (var i = 0; i < 10; i++) {
        var side = r() < 0.5 ? -1 : 1;
        if (r() < 0.6) spawn(2, side * (20 + r()), -(2 + r() * 66), side * (3 + r() * 5), (r() - 0.6) * 3, 1 + r() * 0.6, 0.8 + r() * 0.9);
        else spawn(2, (r() - 0.5) * 36, -0.5, (r() - 0.5) * 6, -(2 + r() * 3), 1 + r() * 0.6, 0.8 + r() * 0.9);
      }
    }
    function burst() {
      var r = Math.random;
      for (var i = 0; i < 26; i++) {
        spawn(1, r() * 15, -(2 + r() * 58), (r() - 0.3) * 22, (r() - 0.5) * 14, 1.6 + r() * 1.2, 0.8 + r() * 0.9);
      }
    }

    function update(dt) {
      t += dt;
      var i;
      pulse = 0; jolt = 0; flash = 0;
      if (kT >= 0) {
        kT += dt;
        for (i = 0; i < KNOCK_TIMES.length; i++) {
          if (!kFired[i] && kT >= KNOCK_TIMES[i]) { kFired[i] = true; puff(); }
          if (kT >= KNOCK_TIMES[i]) {
            var age = kT - KNOCK_TIMES[i];
            pulse += Math.exp(-age * 7) * 0.9;
            jolt += 1.6 * Math.exp(-age * 26) * Math.cos(age * 75);
          }
        }
        if (!burstFired && kT >= OPEN_AT) { burstFired = true; burst(); }
        if (kT >= OPEN_AT) flash = Math.exp(-(kT - OPEN_AT) * 1.8);
        if (kT > KNOCK_END) kT = -1;
      }
      var swinging = kT >= OPEN_AT && kT < CLOSE_AT;
      var tgt = swinging ? KNOCK_DEG : (hover || forced) ? HOVER_DEG : 0;
      var rate = tgt > ang ? (swinging ? 6 : 5) : (kT >= 0 ? 2.6 : 3.5);
      ang += (tgt - ang) * (1 - Math.exp(-rate * dt));
      if (Math.abs(tgt - ang) < 0.01) ang = tgt;

      // embers from the torch tips
      for (i = 0; i < 2; i++) {
        emberAcc[i] += dt * (5 + 3 * flick(i));
        while (emberAcc[i] >= 1) {
          emberAcc[i] -= 1;
          var sg = i ? 1 : -1;
          spawn(0, sg * 39 + (Math.random() - 0.5) * 1.5, -70 - Math.random() * 2, (Math.random() - 0.5) * 4 + sg, -(14 + Math.random() * 12), 0.9 + Math.random() * 0.8, 0.6 + Math.random() * 0.5);
        }
      }
      for (i = parts.length - 1; i >= 0; i--) {
        var p = parts[i];
        p.l -= dt;
        if (p.l <= 0) { parts[i] = parts[parts.length - 1]; parts.pop(); continue; }
        if (p.k === 0) {
          p.vx += (noise(p.sd + t * 2.3) - 0.5) * 30 * dt;
          p.vx *= 1 - 0.8 * dt;
          p.vy *= 1 - 0.3 * dt;
        } else if (p.k === 1) {
          p.vx *= 1 - 1.2 * dt; p.vy *= 1 - 1.2 * dt; p.vy -= 1.5 * dt;
        } else {
          p.vx *= 1 - 1.5 * dt; p.vy *= 1 - 1.5 * dt; p.vy += 0.8 * dt;
        }
        p.x += p.vx * dt;
        p.y += p.vy * dt;
      }
      for (i = 0; i < motes.length; i++) {
        var m = motes[i];
        m.x += (noise(m.ph + t * 0.22) - 0.5) * 5 * dt;
        m.y += ((noise(m.ph + 70 + t * 0.22) - 0.5) * 4 - 0.3) * dt;
        if (m.y < -80) m.y = 14; else if (m.y > 16) m.y = -78;
        if (m.x < -32) m.x = 34; else if (m.x > 34) m.x = -32;
      }
    }

    // ---- loop control -------------------------------------------------------
    function shouldRun() { return !dead && !reduced && visible && !document.hidden && W > 0; }
    function tick(now) {
      raf = 0;
      if (dead) return;
      try {
        var dt = last ? Math.min(0.05, Math.max(0, (now - last) / 1000)) : 1 / 60;
        last = now;
        update(dt);
        draw();
        if (shouldRun()) raf = requestAnimationFrame(tick);
        else last = 0;
      } catch (e) { fail(e); }
    }
    function kick() {
      if (!raf && shouldRun()) { last = 0; raf = requestAnimationFrame(tick); }
    }
    function staticFrame() {
      t = 1.3; ang = 0; pulse = 0; jolt = 0; flash = 0; parts.length = 0;
      draw();
    }
    function onResize(w, h) {
      try {
        if (dead) return;
        if (!layout(w, h)) return;
        if (reduced) staticFrame();
        else { draw(); kick(); }
      } catch (e) { fail(e); }
    }

    var ro = null, io = null;
    if (typeof ResizeObserver === 'function') {
      ro = new ResizeObserver(function (entries) {
        var r = entries[entries.length - 1].contentRect;
        onResize(r.width, r.height);
      });
      ro.observe(scene);
    }
    function onWinResize() { onResize(scene.clientWidth, scene.clientHeight); }
    if (!ro) window.addEventListener('resize', onWinResize);
    onWinResize();

    if (typeof IntersectionObserver === 'function') {
      io = new IntersectionObserver(function (entries) {
        try {
          visible = entries[entries.length - 1].isIntersecting;
          kick();
        } catch (e) { fail(e); }
      });
      io.observe(root);
    }
    function onVis() { try { kick(); } catch (e) { fail(e); } }
    function onEnter() { hover = true; onVis(); }
    function onLeave() { hover = false; onVis(); }
    document.addEventListener('visibilitychange', onVis);
    el.addEventListener('pointerenter', onEnter);
    el.addEventListener('pointerleave', onLeave);

    return {
      knock: function () {
        try {
          if (dead || reduced) return;
          kT = 0; kFired = [false, false, false]; burstFired = false;
          kick();
        } catch (e) { fail(e); }
      },
      setOpen: function (b) {
        try {
          if (dead || reduced) return;
          forced = !!b;
          kick();
        } catch (e) { fail(e); }
      },
      destroy: function () {
        try {
          dead = true;
          if (raf) cancelAnimationFrame(raf);
          raf = 0;
          if (ro) ro.disconnect();
          if (io) io.disconnect();
          window.removeEventListener('resize', onWinResize);
          document.removeEventListener('visibilitychange', onVis);
          el.removeEventListener('pointerenter', onEnter);
          el.removeEventListener('pointerleave', onLeave);
          el.textContent = '';
          bgC = leafC = leafDark = dawnC = crackC = raysC = null;
        } catch (e) { warn(e); }
      }
    };
  }

  window.PD.door = {
    mount: function (el, opts) {
      try {
        return mount(el, opts || {});
      } catch (e) {
        warn(e);
        return { knock: noop, setOpen: noop, destroy: noop };
      }
    }
  };
})();
