/* ambient.js: the world around the page, below the hero. One fixed canvas behind every band.
   - Everywhere: a dawn glow from the lower right that grows as the reader scrolls toward the
     door and a cool night glow at the upper left that fades the other way (two CSS layers),
     and on the canvas (30 frames a second, margins only) fireflies that drift
     in the margins and come to the mouse, and snow in the winter weeks.
   - Wide screens (a margin of 110 px or more beside the content): on the left a cliff with
     stone ledges zigzagging down the page, which the Gnome walks as the reader reads (he stands
     at the reading point and drops to the next ledge at each end; the door waits on the last
     ledge); on the right a waterfall cascading down the cliff, foam at each lip, small pines
     on the rock.
   Usage: PD.ambient.mount({ hero, content, snow, seed }) -> { destroy }. Nothing here takes a
   pointer; prefers-reduced-motion draws still frames on scroll and resize only. */
(function () {
  'use strict';
  var PD = (window.PD = window.PD || {});
  var TAU = Math.PI * 2;

  function mulberry32(a) {
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function canvasOf(w, h) { var c = document.createElement('canvas'); c.width = Math.max(1, w | 0); c.height = Math.max(1, h | 0); return c; }
  function radialSprite(px, stops) {
    var c = canvasOf(px, px), g = c.getContext('2d');
    var gr = g.createRadialGradient(px / 2, px / 2, 0, px / 2, px / 2, px / 2);
    for (var i = 0; i < stops.length; i++) gr.addColorStop(stops[i][0], stops[i][1]);
    g.fillStyle = gr; g.fillRect(0, 0, px, px);
    return c;
  }

  var MIN_GUTTER = 110;     // below this a margin is too narrow for the cliff and the falls
  var LEDGE_GAP = 120;      // page pixels between one ledge and the next
  var LIP_GAP = 300;        // page pixels between the waterfall's lips
  var READ_AT = 0.55;       // the reading point, as a share of the viewport's height

  function mount(opts) {
    try { return mountInner(opts || {}); }
    catch (e) { try { console.warn('PD.ambient: mount failed', e); } catch (_) {} return { destroy: function () {} }; }
  }

  function mountInner(opts) {
    var seed = typeof opts.seed === 'number' ? opts.seed | 0 : 20261215;
    var heroEl = opts.hero || null, contentEl = opts.content || null;
    var snowOn = !!opts.snow;
    var reduced = !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);

    // The two glows are CSS layers whose opacity follows the scroll: the compositor draws them,
    // so they cost nothing per frame.
    var dawnEl = document.createElement('div'), nightEl = document.createElement('div');
    dawnEl.setAttribute('aria-hidden', 'true'); nightEl.setAttribute('aria-hidden', 'true');
    dawnEl.style.cssText = 'position:fixed;inset:0;z-index:0;pointer-events:none;opacity:0;' +
      'background:radial-gradient(ellipse 75% 80% at 102% 108%,rgba(255,150,110,.3),rgba(255,138,107,.1) 40%,rgba(255,138,107,0) 75%)';
    nightEl.style.cssText = 'position:fixed;inset:0;z-index:0;pointer-events:none;opacity:1;' +
      'background:radial-gradient(ellipse 60% 70% at -5% -10%,rgba(120,170,200,.09),rgba(120,170,200,0) 70%)';
    document.body.insertBefore(nightEl, document.body.firstChild);
    document.body.insertBefore(dawnEl, document.body.firstChild);
    function setGlow() {
      var prog = clamp(window.scrollY / Math.max(1, docH - H), 0, 1);
      dawnEl.style.opacity = (0.18 + 0.82 * prog).toFixed(3);
      nightEl.style.opacity = (1 - prog).toFixed(3);
    }

    var canvas = document.createElement('canvas');
    canvas.setAttribute('aria-hidden', 'true');
    canvas.style.cssText = 'position:fixed;inset:0;width:100vw;height:100vh;z-index:0;pointer-events:none;display:block';
    document.body.insertBefore(canvas, document.body.firstChild);
    var ctx = canvas.getContext('2d');
    if (!ctx) { canvas.remove(); return { destroy: function () {} }; }

    var fly = radialSprite(48, [[0, 'rgba(255,240,200,1)'], [0.2, 'rgba(255,200,120,0.6)'], [1, 'rgba(210,142,5,0)']]);
    var lamp = radialSprite(128, [[0, 'rgba(255,230,180,0.9)'], [0.2, 'rgba(255,190,120,0.4)'], [1, 'rgba(255,138,80,0)']]);
    var mist = radialSprite(96, [[0, 'rgba(210,235,240,0.5)'], [1, 'rgba(210,235,240,0)']]);
    var flake = radialSprite(16, [[0, 'rgba(240,246,248,1)'], [0.5, 'rgba(240,246,248,0.6)'], [1, 'rgba(240,246,248,0)']]);

    var W = 0, H = 0, dpr = 1, docH = 0, startY = 0, endY = 0;
    var L = null, R = null;      // the margins: { x0, x1, w } or null when too narrow
    var cliffTileL = null, cliffTileR = null, TILE_H = 640;
    var ledges = [];             // { y, a, b, dir, lantern }
    var lips = [];               // { y, w }
    var pines = [];              // { y, x, s, side }
    var flies = [], flakes = [];
    var rnd = mulberry32(seed);
    var mx = -1e4, my = -1e4, lastZones = '', clearZones = [];
    var raf = 0, dead = false, clock = 0, last = 0;
    var gnome = { x: 0, y: 0, vx: 0, face: 1, t: 0, clip: 'idle', ready: false, set: false };

    if (PD.gnome && PD.gnome.ready && typeof PD.gnome.ready.then === 'function') {
      PD.gnome.ready.then(function () { gnome.ready = true; if (reduced) drawFrame(0); });
    }

    // The cliff's face: pale facets and cracks on a transparent tile, laid down the margin.
    function cliffTile(w, r) {
      var c = canvasOf(w, TILE_H), g = c.getContext('2d');
      for (var i = 0; i < 46; i++) {
        var x = r() * w, y = r() * TILE_H, s = 18 + r() * 46;
        g.beginPath();
        var n = 5 + (r() * 3 | 0);
        for (var k = 0; k < n; k++) {
          var a = k / n * TAU + r() * 0.5, rr = s * (0.55 + r() * 0.45);
          var px = x + Math.cos(a) * rr, py = y + Math.sin(a) * rr * 0.7;
          if (k) g.lineTo(px, py); else g.moveTo(px, py);
        }
        g.closePath();
        var l = 0.025 + r() * 0.05;
        g.fillStyle = 'rgba(160,190,182,' + l.toFixed(3) + ')';
        g.fill();
        // wrap the facet so the tile repeats without a seam
        if (y < s) { g.save(); g.translate(0, TILE_H); g.fill(); g.restore(); }
        if (y > TILE_H - s) { g.save(); g.translate(0, -TILE_H); g.fill(); g.restore(); }
      }
      g.strokeStyle = 'rgba(0,0,0,0.25)'; g.lineWidth = 1;
      for (i = 0; i < 14; i++) {
        var cx = r() * w, cy = r() * TILE_H;
        g.beginPath(); g.moveTo(cx, cy);
        for (k = 0; k < 4; k++) { cx += (r() - 0.5) * 18; cy += 8 + r() * 16; g.lineTo(cx, cy); }
        g.stroke();
      }
      return c;
    }
    // The same rock faded toward the content side, baked once so a frame needs no masking.
    function fadeTile(c, fadeRight) {
      var g = c.getContext('2d'), w = c.width;
      var gr = g.createLinearGradient(fadeRight ? w - 70 : 70, 0, fadeRight ? w : 0, 0);
      gr.addColorStop(0, 'rgba(0,0,0,0)'); gr.addColorStop(1, 'rgba(0,0,0,1)');
      g.globalCompositeOperation = 'destination-out';
      g.fillStyle = gr; g.fillRect(0, 0, w, TILE_H);
      return c;
    }

    function measure() {
      W = window.innerWidth; H = window.innerHeight;
      dpr = Math.min(1.5, window.devicePixelRatio || 1);
      canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
      docH = Math.max(document.documentElement.scrollHeight, document.body.scrollHeight);
      var heroBottom = heroEl ? heroEl.getBoundingClientRect().bottom + window.scrollY : 0;
      startY = heroBottom + 30;
      endY = docH - 90;
      var cr = contentEl ? contentEl.getBoundingClientRect() : { left: W * 0.1, right: W * 0.9 };
      var lw = cr.left - 18, rw = W - cr.right - 18;
      L = lw >= MIN_GUTTER ? { x0: 6, x1: lw, w: lw - 6 } : null;
      R = rw >= MIN_GUTTER ? { x0: cr.right + 18, x1: W - 6, w: rw - 6 } : null;
      var r = mulberry32(seed ^ 0x9e37);
      cliffTileL = L ? fadeTile(cliffTile(Math.ceil(L.w), r), true) : null;
      cliffTileR = R ? fadeTile(cliffTile(Math.ceil(R.w), r), false) : null;

      ledges = [];
      if (L) {
        var n = Math.max(1, Math.floor((endY - startY - 60) / LEDGE_GAP));
        for (var i = 0; i < n; i++) {
          var a = L.x0 + L.w * 0.12, b = L.x0 + L.w * 0.88;
          var under = [];
          for (var k = 0; k <= 8; k++) under.push(8 + r() * 10 * Math.sin(k / 8 * Math.PI) + r() * 3);
          var tufts = [];
          for (k = 0; k < 5; k++) tufts.push([r(), 1.5 + r() * 2.5]);
          ledges.push({ y: startY + 60 + i * LEDGE_GAP, a: a, b: b, dir: i % 2 ? -1 : 1, lantern: i % 3 === 1, ph: r() * TAU, under: under, tufts: tufts });
        }
      }
      lips = []; pines = [];
      if (R) {
        for (var y = startY + 120; y < endY - 40; y += LIP_GAP * (0.8 + r() * 0.4)) lips.push({ y: y, w: 0.9 + r() * 0.35, ph: r() * TAU });
        for (y = startY + 60; y < endY - 30; y += 50 + r() * 90) {
          var side = r() < 0.5 ? -1 : 1;
          pines.push({ y: y, side: side, f: 0.12 + r() * 0.22, s: 22 + r() * 24 });
        }
      }

      // Fireflies and flakes live in screen space, in whichever margins there are (or the page's
      // edges on a narrow screen, few and faint).
      var zones = [];
      if (L) zones.push([L.x0, L.x1]);
      if (R) zones.push([R.x0, R.x1]);
      if (!zones.length) zones.push([0, Math.max(30, cr.left)], [Math.min(W - 30, cr.right), W]);
      clearZones = zones;
      var zoneKey = zones.map(function (z) { return Math.round(z[0]) + ':' + Math.round(z[1]); }).join(',') + ':' + H;
      if (zoneKey === lastZones) { gnome.set = false; return; }
      lastZones = zoneKey;
      var nf = L || R ? 34 : 10;
      flies = [];
      for (i = 0; i < nf; i++) {
        var z = zones[i % zones.length];
        flies.push({ x: z[0] + r() * (z[1] - z[0]), y: r() * H, z: z, ph: r() * TAU, sp: 0.4 + r() * 0.8, blink: r() * TAU, vx: 0, vy: 0 });
      }
      flakes = [];
      if (snowOn) {
        var nfl = L || R ? 70 : 24;
        for (i = 0; i < nfl; i++) {
          z = zones[i % zones.length];
          flakes.push({ x: z[0] + r() * (z[1] - z[0]), y: r() * H, z: z, s: 1.5 + r() * 2.6, v: 18 + r() * 30, ph: r() * TAU });
        }
      }
      gnome.set = false;
    }

    // ------------------------------------------------------------------ the left: cliff, ledges, Gnome
    // The rock, tiled down the margin; it fades in over its first 120 px below the hero.
    function drawCliff(m, tile, sy) {
      var off = ((sy % TILE_H) + TILE_H) % TILE_H;
      var top = Math.max(0, startY - sy - 40);
      if (top >= H) return;
      var FADE = 120, STEPS = 6;
      for (var y = -off; y < H; y += TILE_H) {
        var y0 = Math.max(y, top), y1 = Math.min(y + TILE_H, H);
        while (y0 < y1) {
          var into = y0 - top, alpha = into >= FADE ? 1 : (Math.floor(into / (FADE / STEPS)) + 1) / (STEPS + 1);
          var yEnd = into >= FADE ? y1 : Math.min(y1, top + (Math.floor(into / (FADE / STEPS)) + 1) * (FADE / STEPS));
          if (yEnd <= y0) yEnd = y1;
          ctx.globalAlpha = alpha;
          ctx.drawImage(tile, 0, y0 - y, tile.width, yEnd - y0, m.x0, y0, tile.width, yEnd - y0);
          y0 = yEnd;
        }
      }
      ctx.globalAlpha = 1;
    }

    function drawLedge(l, sy, t) {
      var y = l.y - sy;
      if (y < -40 || y > H + 40) return;
      var a = l.a - 6, b = l.b + 6, n = l.under.length - 1, k;
      // the slab: a flat top and a ragged underside, lit along its upper edge
      ctx.fillStyle = '#1d302d';
      ctx.beginPath(); ctx.moveTo(a, y);
      ctx.lineTo(b, y);
      for (k = n; k >= 0; k--) ctx.lineTo(a + (b - a) * k / n, y + l.under[k]);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = 'rgba(0,0,0,0.3)';
      ctx.beginPath(); ctx.moveTo(a + 4, y + 4); ctx.lineTo(b - 4, y + 4);
      for (k = n; k >= 0; k--) ctx.lineTo(a + (b - a) * k / n, y + l.under[k]);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#4a6661';
      ctx.fillRect(a, y - 1, b - a, 2);
      // snow on it in the winter weeks, moss the rest of the year, in tufts
      ctx.fillStyle = snowOn ? 'rgba(234,242,244,0.85)' : 'rgba(96,150,104,0.7)';
      ctx.fillRect(a + 2, y - 2.5, b - a - 4, 2);
      for (k = 0; k < l.tufts.length; k++) {
        var tx = a + 8 + l.tufts[k][0] * (b - a - 16), tr = l.tufts[k][1];
        ctx.beginPath(); ctx.ellipse(tx, y - 2, tr * 2.2, tr, 0, Math.PI, TAU); ctx.fill();
      }
      if (l.lantern) {
        var px = l.dir > 0 ? l.a + 10 : l.b - 10;
        ctx.strokeStyle = '#3b4a47'; ctx.lineWidth = 1.5;
        ctx.beginPath(); ctx.moveTo(px, y); ctx.lineTo(px, y - 26); ctx.lineTo(px + 6 * l.dir, y - 26); ctx.stroke();
        var fl = 0.75 + 0.25 * Math.sin(t * 7 + l.ph) * Math.sin(t * 3.1 + l.ph * 2);
        ctx.globalCompositeOperation = 'lighter';
        ctx.globalAlpha = 0.5 * fl;
        ctx.drawImage(lamp, px + 6 * l.dir - 26, y - 22 - 26, 52, 52);
        ctx.globalAlpha = 1; ctx.globalCompositeOperation = 'source-over';
        ctx.fillStyle = '#ffd9a8';
        ctx.fillRect(px + 6 * l.dir - 2, y - 24, 4, 5);
      }
    }

    function drawDoor(sy, t) {
      var last = ledges[ledges.length - 1];
      if (!last) return;
      var y = last.y - sy;
      if (y < -60 || y > H + 60) return;
      var x = last.dir > 0 ? last.b - 6 : last.a + 6, w = 16, h = 26;
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.55 + 0.1 * Math.sin(t * 1.3);
      ctx.drawImage(lamp, x - 45, y - h / 2 - 45, 90, 90);
      ctx.globalAlpha = 1; ctx.globalCompositeOperation = 'source-over';
      ctx.fillStyle = '#2a1d17';
      ctx.beginPath(); ctx.moveTo(x - w / 2, y); ctx.lineTo(x - w / 2, y - h + w / 2);
      ctx.arc(x, y - h + w / 2, w / 2, Math.PI, 0); ctx.lineTo(x + w / 2, y); ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#ffcf99';
      ctx.beginPath(); ctx.moveTo(x - w / 2 + 3, y); ctx.lineTo(x - w / 2 + 3, y - h + w / 2);
      ctx.arc(x, y - h + w / 2, w / 2 - 3, Math.PI, 0); ctx.lineTo(x + w / 2 - 3, y); ctx.closePath(); ctx.fill();
    }

    // Where the reading point puts him: on a ledge, partway across, walking its way.
    function gnomeTarget(sy) {
      var n = ledges.length;
      var ry = sy + H * READ_AT - ledges[0].y + LEDGE_GAP * 0.5;
      var i = clamp(Math.floor(ry / LEDGE_GAP), 0, n - 1);
      var f = clamp((ry - i * LEDGE_GAP) / LEDGE_GAP, 0, 1);
      if (ry < 0) f = 0;
      var l = ledges[i];
      var span = l.b - l.a - 26; // he stops short of the door on the last ledge
      var x = l.dir > 0 ? l.a + 10 + f * span : l.b - 10 - f * span;
      return { x: x, y: l.y, dir: l.dir };
    }

    function stepGnome(sy, dt) {
      if (!ledges.length) return;
      var tg = gnomeTarget(sy);
      if (!gnome.set || reduced) { gnome.x = tg.x; gnome.y = tg.y; gnome.face = tg.dir; gnome.set = true; gnome.vx = 0; return; }
      var px = gnome.x;
      if (Math.abs(tg.y - gnome.y) > 1) {
        // a drop (or a climb when reading back up): finish the ledge's end, then fall to the next
        gnome.y += (tg.y - gnome.y) * Math.min(1, dt * 7);
      } else gnome.y = tg.y;
      gnome.x += (tg.x - gnome.x) * Math.min(1, dt * 6);
      gnome.vx = (gnome.x - px) / Math.max(dt, 1e-3);
      if (Math.abs(gnome.vx) > 6) gnome.face = gnome.vx > 0 ? 1 : -1;
      var clip = Math.abs(gnome.vx) > 14 || Math.abs(tg.y - gnome.y) > 2 ? 'run' : 'idle';
      if (clip !== gnome.clip) { gnome.clip = clip; gnome.t = 0; }
      gnome.t += dt;
    }

    function drawGnome(sy) {
      if (!ledges.length || !L) return;
      var x = gnome.x, y = gnome.y - sy;
      if (y < -60 || y > H + 60) return;
      var h = clamp(L.w * 0.15, 26, 40);
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = 0.22;
      ctx.drawImage(lamp, x - h, y - h * 1.3, h * 2, h * 2);
      ctx.globalAlpha = 1; ctx.globalCompositeOperation = 'source-over';
      var drew = false;
      if (gnome.ready && PD.gnome && PD.gnome.draw) {
        try { drew = PD.gnome.draw(ctx, x, y, h, gnome.clip, gnome.t, gnome.face) === true; } catch (_) { drew = false; }
      }
      if (!drew) {
        ctx.fillStyle = '#cdbfae';
        ctx.beginPath(); ctx.ellipse(x, y - h * 0.35, h * 0.16, h * 0.32, 0, 0, TAU); ctx.fill();
        ctx.beginPath(); ctx.arc(x, y - h * 0.82, h * 0.14, 0, TAU); ctx.fill();
      }
    }

    // ------------------------------------------------------------------ the right: the falls
    function drawFalls(sy, t) {
      var m = R, cx = m.x0 + m.w * 0.5, ww = clamp(m.w * 0.2, 18, 46);
      var top = Math.max(-10, startY + 40 - sy), bot = Math.min(H + 10, endY - sy);
      if (bot <= top) return;
      // the water's body
      var g = ctx.createLinearGradient(cx - ww, 0, cx + ww, 0);
      g.addColorStop(0, 'rgba(90,150,170,0)'); g.addColorStop(0.3, 'rgba(110,170,190,0.18)');
      g.addColorStop(0.5, 'rgba(150,200,215,0.26)'); g.addColorStop(0.7, 'rgba(110,170,190,0.18)'); g.addColorStop(1, 'rgba(90,150,170,0)');
      ctx.fillStyle = g;
      ctx.fillRect(cx - ww, top, ww * 2, bot - top);
      // streaks falling at the water's pace, tied to the page so they scroll with it
      ctx.save();
      ctx.beginPath(); ctx.rect(cx - ww, top, ww * 2, bot - top); ctx.clip();
      ctx.lineCap = 'round';
      var n = Math.round(ww / 3.2);
      for (var k = 0; k < n; k++) {
        var fx = cx + ((k + 0.5) / n - 0.5) * ww * 1.6;
        var speed = 150 + ((k * 37) % 60), period = 70 + ((k * 53) % 50), len = 18 + ((k * 29) % 26);
        var ph = (k * 97.3) % period;
        var base = ((t * speed + ph - sy) % period + period) % period;
        ctx.strokeStyle = 'rgba(225,242,246,' + (0.12 + ((k * 13) % 10) / 60).toFixed(3) + ')';
        ctx.lineWidth = 1 + ((k * 7) % 3) * 0.4;
        ctx.beginPath();
        for (var y = top - period + base; y < bot; y += period) { ctx.moveTo(fx, y); ctx.lineTo(fx, y + len); }
        ctx.stroke();
      }
      ctx.restore();
      // a lip of rock at each step, foam and mist where the water lands
      for (var i = 0; i < lips.length; i++) {
        var lp = lips[i], ly = lp.y - sy;
        if (ly < -60 || ly > H + 60) continue;
        var lw = ww * 1.5 * lp.w;
        ctx.fillStyle = '#1c2e2b';
        ctx.beginPath(); ctx.moveTo(cx - lw - 12, ly - 2); ctx.lineTo(cx + lw + 10, ly - 4);
        ctx.lineTo(cx + lw + 4, ly + 6); ctx.lineTo(cx - lw - 6, ly + 7); ctx.closePath(); ctx.fill();
        ctx.globalCompositeOperation = 'lighter';
        ctx.globalAlpha = 0.35 + 0.08 * Math.sin(t * 2 + lp.ph);
        ctx.drawImage(mist, cx - lw * 1.4, ly - 14 - lw * 0.7, lw * 2.8, lw * 1.6);
        ctx.globalAlpha = 1;
        for (var b = 0; b < 9; b++) {
          var bx = cx + Math.sin(b * 2.3 + lp.ph) * lw * 0.8 + Math.sin(t * 3 + b) * 2;
          var by = ly - 4 - Math.abs(Math.sin(t * 4 + b * 1.7)) * 6;
          ctx.globalAlpha = 0.25 + 0.2 * Math.abs(Math.sin(t * 2.6 + b));
          ctx.drawImage(flake, bx - 5, by - 5, 10, 10);
        }
        ctx.globalAlpha = 1; ctx.globalCompositeOperation = 'source-over';
      }
      // pines on the rock either side of the water, side on
      for (i = 0; i < pines.length; i++) {
        var p = pines[i], py = p.y - sy;
        if (py < -50 || py > H + 50 || p.y < startY + 40) continue;
        var px = cx + p.side * (ww + m.w * p.f * 0.9);
        if (px < m.x0 + 8 || px > m.x1 - 8) continue;
        var sway = Math.sin(t * 0.8 + p.y) * 1.2;
        ctx.fillStyle = '#26403c';
        ctx.fillRect(px - 1, py - 4, 2, 6);
        for (var tier = 0; tier < 3; tier++) {
          var tw = p.s * (0.5 - tier * 0.12), ty = py - 2 - tier * p.s * 0.32;
          ctx.beginPath(); ctx.moveTo(px - tw, ty); ctx.lineTo(px + tw, ty); ctx.lineTo(px + sway * (tier + 1) * 0.3, ty - p.s * 0.55); ctx.closePath();
          ctx.fill();
        }
        if (snowOn) {
          ctx.fillStyle = 'rgba(232,240,242,0.55)';
          for (tier = 0; tier < 3; tier++) {
            var sw = p.s * (0.5 - tier * 0.12) * 0.55, sy2 = py - 2 - tier * p.s * 0.32 - p.s * 0.2;
            ctx.beginPath(); ctx.moveTo(px - sw, sy2 + 1.5); ctx.lineTo(px + sw, sy2 + 1.5); ctx.lineTo(px + sway * (tier + 1) * 0.3, sy2 - p.s * 0.3); ctx.closePath(); ctx.fill();
          }
          ctx.fillStyle = '#26403c';
        }
        // a ledge of rock under each tree so it does not float
        ctx.fillStyle = '#1d302d';
        ctx.beginPath(); ctx.moveTo(px - p.s * 0.6, py + 2); ctx.lineTo(px + p.s * 0.6, py + 2); ctx.lineTo(px + p.s * 0.3, py + 7); ctx.lineTo(px - p.s * 0.4, py + 6); ctx.closePath(); ctx.fill();
      }
    }

    // ------------------------------------------------------------------ everywhere
    function stepAndDrawFlies(dt, t, sy) {
      var heroCut = heroEl ? Math.max(0, startY - 30 - sy) : 0;
      ctx.globalCompositeOperation = 'lighter';
      for (var i = 0; i < flies.length; i++) {
        var f = flies[i];
        if (!reduced) {
          var ax = Math.sin(t * f.sp + f.ph) * 9 + Math.sin(t * 0.37 + f.ph * 3) * 6;
          var ay = Math.cos(t * f.sp * 0.8 + f.ph) * 7;
          var dx = mx - f.x, dy = my - f.y, d2 = dx * dx + dy * dy;
          if (d2 < 220 * 220 && mx >= f.z[0] - 40 && mx <= f.z[1] + 40) {
            var d = Math.sqrt(d2) || 1, pull = (1 - d / 220) * 60;
            ax += dx / d * pull; ay += dy / d * pull;
            if (d < 26) { ax -= dx / d * 80; ay -= dy / d * 80; }
          }
          f.vx += (ax - f.vx) * Math.min(1, dt * 1.5);
          f.vy += (ay - f.vy) * Math.min(1, dt * 1.5);
          f.x += f.vx * dt; f.y += f.vy * dt;
          if (f.x < f.z[0]) f.x = f.z[0]; if (f.x > f.z[1]) f.x = f.z[1];
          if (f.y < -20) f.y = H + 10; if (f.y > H + 20) f.y = -10;
        }
        if (f.y < heroCut) continue;
        var bl = 0.5 + 0.5 * Math.sin(t * 1.7 + f.blink);
        ctx.globalAlpha = 0.15 + 0.6 * bl * bl;
        ctx.drawImage(fly, f.x - 9, f.y - 9, 18, 18);
      }
      ctx.globalAlpha = 1; ctx.globalCompositeOperation = 'source-over';
    }

    function stepAndDrawSnow(dt, t, sy) {
      var heroCut = Math.max(0, startY - 30 - sy);
      for (var i = 0; i < flakes.length; i++) {
        var f = flakes[i];
        if (!reduced) {
          f.y += f.v * dt; f.x += Math.sin(t * 0.9 + f.ph) * 10 * dt;
          if (f.y > H + 6) { f.y = -6; f.x = f.z[0] + ((f.x * 7.31 + t * 13) % (f.z[1] - f.z[0])); }
          if (f.x < f.z[0]) f.x = f.z[1]; if (f.x > f.z[1]) f.x = f.z[0];
        }
        if (f.y < heroCut) continue;
        ctx.globalAlpha = 0.55;
        ctx.drawImage(flake, f.x - f.s, f.y - f.s, f.s * 2, f.s * 2);
      }
      ctx.globalAlpha = 1;
    }

    // ------------------------------------------------------------------ the loop
    var lastSy = window.scrollY;
    function drawFrame(dt) {
      var sy = window.scrollY;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      // Only the margins (or, on a narrow screen, the edges the fireflies keep to) are drawn.
      for (var z = 0; z < clearZones.length; z++) ctx.clearRect(clearZones[z][0] - 12, 0, clearZones[z][1] - clearZones[z][0] + 24, H);
      if (L && cliffTileL) drawCliff(L, cliffTileL, sy);
      if (R && cliffTileR) drawCliff(R, cliffTileR, sy);
      if (L && cliffTileL) {
        for (var i = 0; i < ledges.length; i++) drawLedge(ledges[i], sy, clock);
        drawDoor(sy, clock);
        stepGnome(sy, dt);
        drawGnome(sy);
      }
      if (R && cliffTileR) drawFalls(sy, clock);
      stepAndDrawFlies(dt, clock, sy);
      if (snowOn) stepAndDrawSnow(dt, clock, sy);
      lastSy = sy;
    }

    function frame(now) {
      raf = 0;
      if (dead) return;
      if (last && now - last < 31) { raf = requestAnimationFrame(frame); return; } // 30 a second is plenty here
      var dt = last ? Math.min(0.07, (now - last) / 1000) : 0.033;
      last = now; clock += dt;
      try { drawFrame(dt); } catch (e) { dead = true; try { console.warn('PD.ambient: stopped after an error', e); } catch (_) {} return; }
      if (!document.hidden) raf = requestAnimationFrame(frame);
    }
    function start() { if (!raf && !dead && !reduced && !document.hidden) { last = 0; raf = requestAnimationFrame(frame); } }

    function onResize() { if (dead) return; measure(); setGlow(); if (reduced) drawFrame(0); }
    function onScroll() { setGlow(); if (reduced && !dead) drawFrame(0); }
    function onVisibility() { if (document.hidden) { if (raf) cancelAnimationFrame(raf); raf = 0; } else start(); }
    function onPointer(e) { mx = e.clientX; my = e.clientY; }
    function onLeave() { mx = my = -1e4; }

    measure();
    setGlow();
    var ro = null;
    if (window.ResizeObserver) { ro = new ResizeObserver(function () { onResize(); }); ro.observe(document.body); }
    window.addEventListener('resize', onResize);
    window.addEventListener('scroll', onScroll, { passive: true });
    document.addEventListener('visibilitychange', onVisibility);
    window.addEventListener('pointermove', onPointer, { passive: true });
    document.addEventListener('pointerleave', onLeave);
    if (reduced) drawFrame(0); else start();

    return {
      destroy: function () {
        dead = true;
        if (raf) cancelAnimationFrame(raf);
        if (ro) ro.disconnect();
        window.removeEventListener('resize', onResize);
        window.removeEventListener('scroll', onScroll);
        document.removeEventListener('visibilitychange', onVisibility);
        window.removeEventListener('pointermove', onPointer);
        document.removeEventListener('pointerleave', onLeave);
        if (canvas.parentNode) canvas.parentNode.removeChild(canvas);
        if (dawnEl.parentNode) dawnEl.parentNode.removeChild(dawnEl);
        if (nightEl.parentNode) nightEl.parentNode.removeChild(nightEl);
      }
    };
  }

  PD.ambient = { mount: mount };
})();
