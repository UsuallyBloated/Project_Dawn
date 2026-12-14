/* constellation.js: the schedule drawn as a night sky for "The road to the door".
   Each step is a star (x by its week, y by its lane, with a seeded scatter), each dependency a
   faint constellation line, the path to the door a golden line with a light running along it,
   and the door a sun rising on the horizon at the right edge.
   Usage: PD.constellation.mount(el, opts) returns { destroy(), highlight(ids|null) }.
   opts: { rows:[{id,lane,what,week,tentative}], deps:{id:[ids it waits on]},
           lanes:[{id,label,color}], weeks:[{id,label}], path:[ids], slack:{id:days},
           door:{name,label}, onSelect(id), seed }.
   Static layers (sky, Milky Way, background stars, horizon, labels, the sun) are pre-rendered on
   resize; each frame only draws what moves. Glows are pre-rendered sprites, never shadowBlur. */
(function () {
  'use strict';

  var PD = (window.PD = window.PD || {});

  var TAU = Math.PI * 2;
  var INK = '#e9efe9', MUTED = '#a3b5b0', DAWN = '#ffb38a', ROSE = '#ff8a6b', GOLD = '#ffd48a';
  var RUN_T = 3.6;      // seconds the light takes to run the path
  var RUN_GAP = 4.2;    // seconds between runs
  var MIN_HIT = 12;     // hit radius floor in CSS px (24 px targets)
  var DPR_CAP = 2;

  var warned = false;
  function warn(e) {
    if (warned) return;
    warned = true;
    try { console.warn('constellation:', e); } catch (_) { /* nothing */ }
  }

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function lerp(a, b, t) { return a + (b - a) * t; }

  function mulberry32(a) {
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function hashStr(s) {
    var h = 2166136261;
    for (var i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); }
    return h >>> 0;
  }
  function gauss(rnd) {
    return (rnd() + rnd() + rnd() + rnd() - 2) / 2;
  }

  function hexRgb(hex) {
    var h = String(hex || '#ffffff').replace('#', '');
    if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
    var n = parseInt(h, 16);
    if (isNaN(n)) n = 0xffffff;
    return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
  }
  function rgba(c, a) { return 'rgba(' + c[0] + ',' + c[1] + ',' + c[2] + ',' + a + ')'; }
  function mix(c, d, t) { return [Math.round(lerp(c[0], d[0], t)), Math.round(lerp(c[1], d[1], t)), Math.round(lerp(c[2], d[2], t))]; }

  function canvasOf(w, h) {
    var c = document.createElement('canvas');
    c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h));
    return c;
  }
  // A soft radial glow, white-hot in the middle when hot > 0.
  function glowSprite(rgb, px, hot) {
    var c = canvasOf(px, px), g = c.getContext('2d'), r = px / 2;
    var gr = g.createRadialGradient(r, r, 0, r, r, r);
    var core = hot ? mix(rgb, [255, 255, 255], hot) : rgb;
    gr.addColorStop(0, rgba(core, 1));
    gr.addColorStop(0.12, rgba(rgb, 0.55));
    gr.addColorStop(0.35, rgba(rgb, 0.16));
    gr.addColorStop(1, rgba(rgb, 0));
    g.fillStyle = gr; g.fillRect(0, 0, px, px);
    return c;
  }
  // Four thin diffraction spikes, faded at their tips.
  function spikeSprite(rgb, px) {
    var c = canvasOf(px, px), g = c.getContext('2d'), r = px / 2;
    var h = g.createLinearGradient(0, 0, px, 0);
    h.addColorStop(0, rgba(rgb, 0)); h.addColorStop(0.5, rgba(rgb, 0.9)); h.addColorStop(1, rgba(rgb, 0));
    g.fillStyle = h; g.fillRect(0, r - 0.6, px, 1.2);
    var v = g.createLinearGradient(0, 0, 0, px);
    v.addColorStop(0, rgba(rgb, 0)); v.addColorStop(0.5, rgba(rgb, 0.9)); v.addColorStop(1, rgba(rgb, 0));
    g.fillStyle = v; g.fillRect(r - 0.6, 0, 1.2, px);
    return c;
  }

  // Wraps text to a width, at most maxLines lines; the last line ends with an ellipsis if cut.
  function wrap(ctx, text, width, maxLines) {
    var words = String(text || '').split(/\s+/).filter(Boolean), lines = [], cur = '';
    for (var i = 0; i < words.length; i++) {
      var tryLine = cur ? cur + ' ' + words[i] : words[i];
      if (ctx.measureText(tryLine).width <= width || !cur) cur = tryLine;
      else { lines.push(cur); cur = words[i]; if (lines.length === maxLines) break; }
    }
    if (lines.length < maxLines && cur) lines.push(cur);
    else if (cur && lines.length === maxLines) lines[maxLines - 1] = lines[maxLines - 1].replace(/\s*\S*$/, '') + '…';
    return lines;
  }

  function mount(el, opts) {
    var noop = { destroy: function () {}, highlight: function () {} };
    try { return mountInner(el, opts || {}); } catch (e) { warn(e); return noop; }
  }

  function mountInner(el, opts) {
    var rows = Array.isArray(opts.rows) ? opts.rows : [];
    var lanes = Array.isArray(opts.lanes) && opts.lanes.length ? opts.lanes : [{ id: '', label: '', color: INK }];
    var weeks = Array.isArray(opts.weeks) && opts.weeks.length ? opts.weeks : [{ id: '', label: '' }];
    var deps = opts.deps || {};
    var pathIds = Array.isArray(opts.path) ? opts.path : [];
    var slack = opts.slack || {};
    var door = opts.door || {};
    var onSelect = typeof opts.onSelect === 'function' ? opts.onSelect : null;
    var seed = opts.seed != null ? (opts.seed >>> 0) : hashStr(rows.map(function (r) { return r.id; }).join(','));

    var laneIdx = {}, weekIdx = {};
    lanes.forEach(function (l, i) { laneIdx[l.id] = i; l._rgb = hexRgb(l.color); });
    weeks.forEach(function (w, i) { weekIdx[w.id] = i; });

    // Stars, one per row, with the links in both directions.
    var stars = [], byId = {};
    rows.forEach(function (r) {
      if (!r || r.id == null || byId[r.id]) return;
      var li = laneIdx[r.lane]; if (li == null) li = Math.floor(lanes.length / 2);
      var wi = weekIdx[r.week]; if (wi == null) wi = weeks.length - 1;
      var s = { id: String(r.id), row: r, li: li, wi: wi, lane: lanes[li], rgb: lanes[li]._rgb,
                tentative: !!r.tentative, ups: [], downs: [], x: 0, y: 0, r: 3,
                phase: 0, speed: 1, onPath: false };
      stars.push(s); byId[s.id] = s;
    });
    var links = [];
    stars.forEach(function (s) {
      var w = deps[s.id];
      if (!Array.isArray(w)) return;
      w.forEach(function (u) {
        var a = byId[u];
        if (!a || a === s) return;
        s.ups.push(a); a.downs.push(s);
        links.push({ from: a, to: s });
      });
    });
    var path = [];
    pathIds.forEach(function (id) { var s = byId[id]; if (s) { s.onPath = true; path.push(s); } });

    // Importance and twinkle, fixed for the life of the mount.
    var rndFixed = mulberry32(seed ^ 0x9e3779b9);
    stars.forEach(function (s) {
      var sl = slack[s.id];
      var imp = typeof sl === 'number' && isFinite(sl) ? 1 - clamp(sl / 12, 0, 1) : 0.4;
      if (s.onPath) imp = Math.max(imp, 0.7);
      s.imp = imp;
      s.phase = rndFixed() * TAU;
      s.speed = 0.7 + rndFixed() * 1.4;
    });

    // DOM: a canvas filling el, and a tooltip.
    var cs = window.getComputedStyle(el);
    var setPos = false;
    if (cs.position === 'static') { el.style.position = 'relative'; setPos = true; }
    var autoH = el.clientHeight < 50;
    var canvas = document.createElement('canvas');
    canvas.style.cssText = 'display:block;width:100%;touch-action:manipulation;';
    canvas.setAttribute('role', 'img');
    canvas.setAttribute('aria-label', 'The schedule as a night sky: each step a star, each dependency a line, the path to the door in gold.');
    if (!autoH) canvas.style.height = '100%';
    el.appendChild(canvas);
    var ctx = canvas.getContext('2d');

    var tip = document.createElement('div');
    tip.style.cssText = 'position:absolute;left:0;top:0;z-index:5;pointer-events:none;display:none;' +
      'max-width:260px;padding:7px 10px;border-radius:9px;background:rgba(11,23,22,.95);' +
      'border:1px solid #26403d;color:' + INK + ';font:13px/1.4 Inter,system-ui,sans-serif;' +
      'box-shadow:0 6px 18px rgba(0,0,0,.45);';
    var tipHead = document.createElement('div');
    tipHead.style.cssText = 'font-weight:600;margin-bottom:2px;';
    var tipBody = document.createElement('div');
    tipBody.style.cssText = 'color:' + MUTED + ';';
    tip.appendChild(tipHead); tip.appendChild(tipBody);
    el.appendChild(tip);

    var reduced = false;
    try { reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (_) { /* nothing */ }

    // Geometry, rebuilt on resize.
    var W = 0, H = 0, dpr = 1, phone = false;
    var G = {};
    var bg = null, sprites = {}, white = null, goldGlow = null, spike = null, sunGlow = null;

    function layout() {
      var w = el.clientWidth || 1200;
      phone = w < 560;
      var h = autoH ? (phone ? 520 : 620) : (el.clientHeight || (phone ? 520 : 620));
      if (autoH) canvas.style.height = h + 'px';
      W = w; H = h;
      dpr = Math.min(DPR_CAP, window.devicePixelRatio || 1);
      canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);

      G.bottom = phone ? 30 : 36;
      G.horizon = H - G.bottom;
      G.doorW = phone ? 74 : Math.max(150, W * 0.14);
      G.x0 = phone ? 14 : 96;
      G.x1 = W - G.doorW - (phone ? 4 : 10);
      G.y0 = phone ? 24 : 28;
      G.y1 = G.horizon - (phone ? 16 : 22);
      G.colW = (G.x1 - G.x0) / weeks.length;
      G.bandH = (G.y1 - G.y0) / lanes.length;
      G.sunR = phone ? 22 : 36;
      G.sunX = W - G.doorW * (phone ? 0.42 : 0.46);
      G.sunY = G.horizon + G.sunR * 0.28;
      G.rMin = phone ? 2.0 : 2.4;
      G.rMax = phone ? 5.0 : 6.2;

      placeStars();
      buildSprites();
      buildBackground();
      buildPath();
    }

    function placeStars() {
      var rnd = mulberry32(seed);
      var groups = {};
      stars.forEach(function (s) {
        var k = s.wi + ':' + s.li;
        (groups[k] = groups[k] || []).push(s);
      });
      Object.keys(groups).forEach(function (k) {
        var g = groups[k], n = g.length;
        g.forEach(function (s, i) {
          var colL = G.x0 + G.colW * s.wi, bandT = G.y0 + G.bandH * s.li;
          var fx = (i + 0.5) / n;
          s.x = colL + G.colW * (0.14 + 0.72 * fx) + (rnd() - 0.5) * G.colW * 0.22 / n;
          var off = n > 1 ? (i % 2 ? 0.2 : -0.2) : 0;
          s.y = bandT + G.bandH * (0.5 + off + (rnd() - 0.5) * 0.4);
          s.r = lerp(G.rMin, G.rMax, s.imp);
        });
      });
      // Push apart any pair closer than minD, kept inside its own week and lane.
      var minD = phone ? 22 : 32;
      for (var it = 0; it < 40; it++) {
        for (var a = 0; a < stars.length; a++) {
          for (var b = a + 1; b < stars.length; b++) {
            var A = stars[a], B = stars[b];
            var dx = B.x - A.x, dy = B.y - A.y, d = Math.sqrt(dx * dx + dy * dy) || 0.01;
            if (d < minD) {
              var push = (minD - d) / 2;
              var ux = dx / d, uy = dy / d;
              A.x -= ux * push; A.y -= uy * push; B.x += ux * push; B.y += uy * push;
            }
          }
        }
        stars.forEach(function (s) {
          var colL = G.x0 + G.colW * s.wi, bandT = G.y0 + G.bandH * s.li;
          var pad = s.r + 5;
          s.x = clamp(s.x, colL + Math.min(pad + 2, G.colW / 2), colL + G.colW - Math.min(pad + 2, G.colW / 2));
          s.y = clamp(s.y, bandT + Math.min(pad, G.bandH / 2), bandT + G.bandH - Math.min(pad, G.bandH / 2));
        });
      }
    }

    function buildSprites() {
      sprites = {};
      lanes.forEach(function (l) { sprites[l.id] = glowSprite(l._rgb, 96, 0.55); });
      white = glowSprite([255, 255, 255], 32, 0);
      goldGlow = glowSprite(hexRgb(GOLD), 64, 0.7);
      spike = spikeSprite([255, 255, 255], 96);
      sunGlow = glowSprite(hexRgb(DAWN), 256, 0.2);
    }

    // The path's polyline: every path star in order, then the sun.
    var poly = [], polyLen = 0;
    function buildPath() {
      poly = path.map(function (s) { return { x: s.x, y: s.y }; });
      if (poly.length) poly.push({ x: G.sunX - G.sunR * 0.3, y: G.sunY - G.sunR * 0.55 });
      polyLen = 0;
      for (var i = 1; i < poly.length; i++) {
        poly[i].d = Math.hypot(poly[i].x - poly[i - 1].x, poly[i].y - poly[i - 1].y);
        polyLen += poly[i].d;
      }
    }
    function pointAt(dist) {
      for (var i = 1; i < poly.length; i++) {
        if (dist <= poly[i].d || i === poly.length - 1) {
          var t = poly[i].d ? clamp(dist / poly[i].d, 0, 1) : 0;
          return { x: lerp(poly[i - 1].x, poly[i].x, t), y: lerp(poly[i - 1].y, poly[i].y, t) };
        }
        dist -= poly[i].d;
      }
      return poly[0] || { x: 0, y: 0 };
    }

    function buildBackground() {
      bg = canvasOf(W * dpr, H * dpr);
      var g = bg.getContext('2d');
      g.setTransform(dpr, 0, 0, dpr, 0, 0);
      var rnd = mulberry32(seed ^ 0x51ed27);

      // Sky: deep at the top, a little warmer toward the horizon, dawn on the right.
      var sky = g.createLinearGradient(0, 0, 0, G.horizon);
      sky.addColorStop(0, '#040a0e'); sky.addColorStop(0.55, '#081413'); sky.addColorStop(1, '#122220');
      g.fillStyle = sky; g.fillRect(0, 0, W, H);
      var dawn = g.createRadialGradient(G.sunX, G.horizon, 0, G.sunX, G.horizon, Math.max(W * 0.55, 260));
      dawn.addColorStop(0, 'rgba(255,138,107,.34)'); dawn.addColorStop(0.35, 'rgba(255,138,107,.12)');
      dawn.addColorStop(1, 'rgba(255,138,107,0)');
      g.fillStyle = dawn; g.fillRect(0, 0, W, H);

      // The Milky Way: soft blobs and fine dust scattered along a curve from low left to high right.
      var band = function (t) {
        return { x: lerp(-W * 0.05, W * 0.92, t), y: lerp(G.horizon * 0.95, G.horizon * 0.06, t) + Math.sin(t * 3.1) * G.horizon * 0.06 };
      };
      var bw = Math.max(40, Math.min(W, H) * 0.13);
      var cool = glowSprite([150, 178, 200], 64, 0), warm = glowSprite([214, 186, 170], 64, 0);
      g.globalCompositeOperation = 'lighter';
      var blobs = Math.round(W * 0.32);
      for (var i = 0; i < blobs; i++) {
        var t = rnd(), p = band(t), off = gauss(rnd) * bw;
        var sz = bw * (0.6 + rnd() * 1.6);
        g.globalAlpha = 0.016 + rnd() * 0.022;
        g.drawImage(rnd() < 0.8 ? cool : warm, p.x - sz / 2 - off * 0.35, p.y - sz / 2 + off, sz, sz);
      }
      var dust = Math.round(W * 1.6);
      for (i = 0; i < dust; i++) {
        t = rnd(); p = band(t); off = gauss(rnd) * bw * 0.8;
        g.globalAlpha = 0.07 + rnd() * 0.2;
        g.fillStyle = rnd() < 0.85 ? '#cfdde6' : '#ffe2cc';
        g.fillRect(p.x - off * 0.35, p.y + off, 0.8, 0.8);
      }
      // Dark rifts down the middle of the band.
      g.globalCompositeOperation = 'source-over';
      var dark = glowSprite([4, 10, 14], 64, 0);
      for (i = 0; i < Math.round(W * 0.05); i++) {
        t = rnd(); p = band(t); off = gauss(rnd) * bw * 0.25;
        sz = bw * (0.3 + rnd() * 0.6);
        g.globalAlpha = 0.18 + rnd() * 0.2;
        g.drawImage(dark, p.x - sz / 2, p.y - sz / 2 + off, sz, sz);
      }

      // Dim background stars over the whole sky.
      g.globalCompositeOperation = 'lighter';
      var count = Math.round(W * H / 1400);
      for (i = 0; i < count; i++) {
        var x = rnd() * W, y = rnd() * G.horizon, b = rnd();
        var a = 0.15 + b * b * 0.6;
        g.globalAlpha = a * (1 - 0.4 * clamp((x - (W - G.doorW * 2)) / (G.doorW * 2), 0, 1));
        g.fillStyle = b > 0.93 ? '#ffe8d4' : '#dfe9ef';
        var s = b > 0.97 ? 1.6 : b > 0.8 ? 1.1 : 0.7;
        g.fillRect(x, y, s, s);
        if (b > 0.985) { g.globalAlpha = 0.25; g.drawImage(white, x - 6, y - 6, 12, 12); }
      }
      g.globalAlpha = 1;

      // The sun, half over the horizon, inside its own glow.
      g.globalAlpha = 0.85;
      var sg = G.sunR * 6.5;
      g.drawImage(sunGlow, G.sunX - sg / 2, G.sunY - sg / 2, sg, sg);
      g.globalCompositeOperation = 'source-over';
      g.globalAlpha = 1;
      var disc = g.createRadialGradient(G.sunX, G.sunY - G.sunR * 0.3, 0, G.sunX, G.sunY, G.sunR);
      disc.addColorStop(0, '#fff4df'); disc.addColorStop(0.55, '#ffd2a8'); disc.addColorStop(1, '#ff9b78');
      g.fillStyle = disc;
      g.beginPath(); g.arc(G.sunX, G.sunY, G.sunR, 0, TAU); g.fill();

      // The ground: low rolling hills below the horizon, darker than the sky.
      var gr = g.createLinearGradient(0, G.horizon - 10, 0, H);
      gr.addColorStop(0, '#0a1514'); gr.addColorStop(1, '#050b0b');
      g.fillStyle = gr;
      g.beginPath(); g.moveTo(0, H);
      for (x = 0; x <= W + 4; x += 4) {
        var hy = G.horizon + 3 - Math.sin(x * 0.011 + 1.3) * 3 - Math.sin(x * 0.027) * 1.6;
        if (x > G.sunX - G.sunR * 1.4 && x < G.sunX + G.sunR * 1.4) hy += 2;
        g.lineTo(x, hy);
      }
      g.lineTo(W, H); g.closePath(); g.fill();
      var rim = g.createLinearGradient(G.sunX - W * 0.4, 0, W, 0);
      rim.addColorStop(0, 'rgba(255,179,138,0)'); rim.addColorStop(0.75, 'rgba(255,179,138,.5)'); rim.addColorStop(1, 'rgba(255,179,138,.2)');
      g.strokeStyle = rim; g.lineWidth = 1;
      g.beginPath();
      for (x = 0; x <= W + 4; x += 4) {
        hy = G.horizon + 3 - Math.sin(x * 0.011 + 1.3) * 3 - Math.sin(x * 0.027) * 1.6;
        if (x > G.sunX - G.sunR * 1.4 && x < G.sunX + G.sunR * 1.4) hy += 2;
        if (x === 0) g.moveTo(x, hy); else g.lineTo(x, hy);
      }
      g.stroke();

      // Faint lane bands and their names at the left edge.
      for (i = 1; i < lanes.length; i++) {
        var ly = Math.round(G.y0 + G.bandH * i) + 0.5;
        var lg = g.createLinearGradient(G.x0, 0, G.x1, 0);
        lg.addColorStop(0, 'rgba(233,239,233,.05)'); lg.addColorStop(1, 'rgba(233,239,233,0)');
        g.strokeStyle = lg; g.setLineDash([2, 6]);
        g.beginPath(); g.moveTo(phone ? 0 : 8, ly); g.lineTo(G.x1, ly); g.stroke();
      }
      g.setLineDash([]);
      g.textBaseline = 'middle';
      lanes.forEach(function (l, li) {
        var y = G.y0 + G.bandH * li;
        g.fillStyle = rgba(l._rgb, phone ? 0.6 : 0.65);
        if (phone) {
          g.font = '600 10px Inter, system-ui, sans-serif'; g.textAlign = 'left';
          g.fillText(String(l.label || '').toUpperCase(), 6, y + 9);
        } else {
          g.font = '600 11px Inter, system-ui, sans-serif'; g.textAlign = 'left';
          g.fillText(String(l.label || '').toUpperCase(), 16, y + G.bandH / 2);
        }
      });

      // Week ticks on the horizon and the week labels on the ground.
      g.textAlign = 'center';
      g.font = (phone ? '500 10px ' : '500 12px ') + 'Inter, system-ui, sans-serif';
      weeks.forEach(function (w, wi) {
        var cx = G.x0 + G.colW * (wi + 0.5);
        g.fillStyle = 'rgba(163,181,176,.6)';
        var lab = String(w.label || '');
        if (g.measureText(lab).width > G.colW - 4) lab = lab.replace(/^week( of)?\s+/i, '');
        var words = lab.split(/\s+/);
        for (var n = words.length - 1; n > 0 && g.measureText(lab).width > G.colW - 4; n--) lab = words.slice(-n).join(' ');
        g.fillText(lab, cx, G.horizon + G.bottom * 0.56);
        if (wi > 0) {
          var tx = Math.round(G.x0 + G.colW * wi) + 0.5;
          var tg = g.createLinearGradient(0, G.y0, 0, G.horizon);
          tg.addColorStop(0, 'rgba(233,239,233,0)'); tg.addColorStop(1, 'rgba(233,239,233,.05)');
          g.strokeStyle = tg;
          g.beginPath(); g.moveTo(tx, G.y0); g.lineTo(tx, G.horizon); g.stroke();
        }
      });

      // The door's name and label above the sun.
      var tw = phone ? G.doorW + 26 : Math.min(G.doorW + 30, 230);
      var right = W - (phone ? 6 : 14);
      g.textAlign = 'right'; g.textBaseline = 'alphabetic';
      g.font = (phone ? '700 13px ' : '700 18px ') + 'Cinzel, Georgia, serif';
      var nameLines = wrap(g, door.name || '', tw, 2);
      g.font = (phone ? '400 11px ' : '400 13px ') + 'Inter, system-ui, sans-serif';
      var labLines = wrap(g, door.label || '', tw, 2);
      var nameLH = phone ? 16 : 22, labLH = phone ? 14 : 17;
      var top = G.sunY - G.sunR - (phone ? 18 : 28) - labLines.length * labLH - nameLines.length * nameLH;
      g.font = (phone ? '700 13px ' : '700 18px ') + 'Cinzel, Georgia, serif';
      g.fillStyle = DAWN;
      nameLines.forEach(function (ln, k) { g.fillText(ln, right, top + nameLH * (k + 1) - 4); });
      g.font = (phone ? '400 11px ' : '400 13px ') + 'Inter, system-ui, sans-serif';
      g.fillStyle = '#f3d6c4';
      labLines.forEach(function (ln, k) { g.fillText(ln, right, top + nameLines.length * nameLH + labLH * (k + 1)); });
    }

    // State.
    var hover = null, hiSet = null, raf = 0, running = false, onScreen = true, dead = false, failed = false;
    var shoot = null, nextShoot = 6 + Math.random() * 8, lastT = 0;
    var rndLive = mulberry32(seed ^ 0xabcdef);

    function related(s) {
      var set = {};
      set[s.id] = 1;
      s.ups.forEach(function (u) { set[u.id] = 1; });
      s.downs.forEach(function (d) { set[d.id] = 1; });
      return set;
    }

    function drawLine(a, b, trimA, trimB) {
      var dx = b.x - a.x, dy = b.y - a.y, d = Math.hypot(dx, dy);
      if (d <= trimA + trimB + 1) return;
      var ux = dx / d, uy = dy / d;
      ctx.moveTo(a.x + ux * trimA, a.y + uy * trimA);
      ctx.lineTo(b.x - ux * trimB, b.y - uy * trimB);
    }

    function draw(t) {
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      ctx.drawImage(bg, 0, 0);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

      var rel = hover ? related(hover) : null;
      var anyHi = !hover && hiSet && hiSet.size ? hiSet : null;

      // The sun breathes.
      ctx.globalCompositeOperation = 'lighter';
      var pulse = 0.5 + 0.5 * Math.sin(t * 0.6);
      var sg = G.sunR * (4.2 + pulse * 0.6);
      ctx.globalAlpha = 0.14 + pulse * 0.08 + arrival(t) * 0.35;
      ctx.drawImage(sunGlow, G.sunX - sg / 2, G.sunY - sg / 2, sg, sg);

      // Dependency lines.
      ctx.globalCompositeOperation = 'source-over';
      ctx.lineWidth = 1;
      for (var i = 0; i < links.length; i++) {
        var L = links[i], a = 0.3, col = 'rgba(200,220,232,';
        if (rel) {
          var on = L.from === hover || L.to === hover;
          a = on ? 0.85 : 0.05;
          if (on) col = L.to === hover ? 'rgba(255,212,170,' : 'rgba(190,215,255,';
        } else if (anyHi) {
          a = anyHi.has(L.from.id) && anyHi.has(L.to.id) ? 0.5 : 0.08;
        }
        ctx.strokeStyle = col + a + ')';
        ctx.lineWidth = rel && a > 0.5 ? 1.4 : 1;
        ctx.beginPath(); drawLine(L.from, L.to, L.from.r + 3, L.to.r + 3); ctx.stroke();
      }

      // The path to the door, gold, shimmering.
      if (poly.length > 1) {
        var dimP = rel ? 0.35 : anyHi ? 0.6 : 1;
        var sh = 0.5 + 0.5 * Math.sin(t * 1.3);
        ctx.globalCompositeOperation = 'lighter';
        ctx.lineCap = 'round';
        ctx.strokeStyle = 'rgba(255,180,90,' + (0.12 * dimP) + ')'; ctx.lineWidth = 6;
        ctx.beginPath();
        for (i = 1; i < poly.length; i++) drawLine(poly[i - 1], poly[i], i === 1 ? path[0].r + 3 : path[i - 1].r + 3, i < path.length ? path[i].r + 3 : G.sunR * 0.2);
        ctx.stroke();
        ctx.strokeStyle = 'rgba(255,200,110,' + ((0.62 + sh * 0.22) * dimP) + ')'; ctx.lineWidth = 1.8;
        ctx.stroke();
        // The running light.
        if (!reduced && polyLen > 0) {
          var cyc = t % (RUN_T + RUN_GAP);
          if (cyc < RUN_T) {
            var p = cyc / RUN_T, ease = p < 0.5 ? 2 * p * p : 1 - Math.pow(-2 * p + 2, 2) / 2;
            for (var k = 7; k >= 0; k--) {
              var dd = ease * polyLen - k * (phone ? 6 : 9);
              if (dd < 0) continue;
              var q = pointAt(dd), sz = (phone ? 16 : 22) * (1 - k / 9);
              ctx.globalAlpha = (k === 0 ? 0.95 : 0.4 * (1 - k / 8)) * dimP;
              ctx.drawImage(goldGlow, q.x - sz / 2, q.y - sz / 2, sz, sz);
            }
          }
        }
        ctx.globalAlpha = 1;
        ctx.lineCap = 'butt';
      }

      // Stars.
      for (i = 0; i < stars.length; i++) {
        var s = stars[i];
        var tw = reduced ? 0.85 : 0.72 + 0.28 * Math.sin(t * s.speed + s.phase);
        var alpha = s.tentative ? 0.55 : 1, scale = 1;
        if (rel) {
          if (!rel[s.id]) alpha *= 0.28;
          else if (s === hover) { scale = 1.35; alpha = 1; }
        } else if (anyHi) {
          if (anyHi.has(s.id)) { scale = 1.3; alpha = 1; } else alpha *= 0.3;
        }
        var r = s.r * scale;
        var spr = sprites[s.lane.id];
        ctx.globalCompositeOperation = 'lighter';
        var gs = r * (s.tentative ? 7 : 9) * (0.85 + 0.25 * tw);
        ctx.globalAlpha = alpha * (s.tentative ? 0.5 : 0.8) * (0.7 + 0.3 * tw);
        ctx.drawImage(spr, s.x - gs / 2, s.y - gs / 2, gs, gs);
        if (!s.tentative && s.imp > 0.55) {
          var sp = r * (5 + 4 * s.imp) * (0.8 + 0.3 * tw);
          ctx.globalAlpha = alpha * 0.35 * tw;
          ctx.drawImage(spike, s.x - sp / 2, s.y - sp / 2, sp, sp);
        }
        ctx.globalCompositeOperation = 'source-over';
        ctx.globalAlpha = alpha;
        if (s.tentative) {
          ctx.strokeStyle = rgba(mix(s.rgb, [255, 255, 255], 0.35), 0.85);
          ctx.lineWidth = 1.3;
          ctx.beginPath(); ctx.arc(s.x, s.y, r, 0, TAU); ctx.stroke();
        } else {
          ctx.fillStyle = rgba(mix(s.rgb, [255, 255, 255], 0.55 + 0.25 * tw), 1);
          ctx.beginPath(); ctx.arc(s.x, s.y, r * (0.62 + 0.1 * tw), 0, TAU); ctx.fill();
        }
        if ((anyHi && anyHi.has(s.id)) || s === hover) {
          ctx.strokeStyle = 'rgba(255,212,170,' + (0.5 + 0.3 * tw) + ')';
          ctx.lineWidth = 1;
          ctx.beginPath(); ctx.arc(s.x, s.y, r + 6, 0, TAU); ctx.stroke();
        }
      }
      ctx.globalAlpha = 1;

      // An occasional shooting star.
      if (!reduced) drawShoot(t);
    }

    // A brief swell of the sun as the running light arrives.
    function arrival(t) {
      if (reduced || poly.length < 2) return 0;
      var cyc = t % (RUN_T + RUN_GAP) - RUN_T;
      return cyc >= 0 && cyc < 1.2 ? Math.sin(cyc / 1.2 * Math.PI) : 0;
    }

    function drawShoot(t) {
      if (!shoot && t > nextShoot) {
        var sx = lerp(W * 0.1, W * 0.75, rndLive()), sy = lerp(G.y0, G.horizon * 0.4, rndLive());
        var ang = lerp(0.35, 0.75, rndLive()) * (rndLive() < 0.7 ? 1 : -1);
        var spd = (phone ? 380 : 620) * (0.8 + rndLive() * 0.4);
        shoot = { x: sx, y: sy, vx: Math.cos(ang) * spd * (ang > 0 ? 1 : -1), vy: Math.abs(Math.sin(ang)) * spd, t0: t, life: 0.9 };
        nextShoot = t + 9 + rndLive() * 14;
      }
      if (!shoot) return;
      var age = t - shoot.t0;
      if (age > shoot.life) { shoot = null; return; }
      var hx = shoot.x + shoot.vx * age, hy = shoot.y + shoot.vy * age;
      var len = phone ? 80 : 130, sp = Math.hypot(shoot.vx, shoot.vy);
      var tx = hx - shoot.vx / sp * len, ty = hy - shoot.vy / sp * len;
      var fade = Math.sin(age / shoot.life * Math.PI);
      var lg = ctx.createLinearGradient(tx, ty, hx, hy);
      lg.addColorStop(0, 'rgba(233,239,233,0)');
      lg.addColorStop(1, 'rgba(255,240,225,' + (0.8 * fade) + ')');
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = lg; ctx.lineWidth = 1.4; ctx.lineCap = 'round';
      ctx.beginPath(); ctx.moveTo(tx, ty); ctx.lineTo(hx, hy); ctx.stroke();
      ctx.globalAlpha = fade;
      ctx.drawImage(white, hx - 6, hy - 6, 12, 12);
      ctx.globalAlpha = 1; ctx.lineCap = 'butt';
      ctx.globalCompositeOperation = 'source-over';
    }

    function safeDraw(t) {
      if (failed) return;
      try { draw(t); } catch (e) { failed = true; warn(e); stop(); }
    }

    function frame(ts) {
      raf = 0;
      if (!running) return;
      lastT = ts / 1000;
      safeDraw(lastT);
      if (running && !failed) raf = requestAnimationFrame(frame);
    }
    function start() {
      if (dead || failed || reduced || running) return;
      running = true;
      raf = requestAnimationFrame(frame);
    }
    function stop() {
      running = false;
      if (raf) cancelAnimationFrame(raf);
      raf = 0;
    }
    function sync() {
      if (dead) return;
      if (reduced) { safeDraw(4.2); return; }
      if (onScreen && !document.hidden) start(); else stop();
    }
    // Redraws now when nothing is animating (reduced motion, paused), else the loop picks it up.
    function poke() {
      if (!running) safeDraw(reduced ? 4.2 : lastT);
    }

    // Pointer: hover shows the tooltip and lights the links; a click selects.
    function hit(ev) {
      var b = canvas.getBoundingClientRect();
      var x = ev.clientX - b.left, y = ev.clientY - b.top, best = null, bd = Infinity;
      for (var i = 0; i < stars.length; i++) {
        var s = stars[i], d = Math.hypot(s.x - x, s.y - y), lim = Math.max(MIN_HIT, s.r + 8);
        if (d <= lim && d < bd) { bd = d; best = s; }
      }
      return best;
    }
    function showTip(s) {
      if (!s) { tip.style.display = 'none'; return; }
      tipHead.textContent = s.id + ' · ' + (s.lane.label || s.lane.id || '') + (s.tentative ? ' (tentative)' : '');
      tipHead.style.color = rgba(mix(s.rgb, [255, 255, 255], 0.35), 1);
      var w = String(s.row.what || '');
      tipBody.textContent = w.length > 110 ? w.slice(0, 107).replace(/\s+\S*$/, '') + '…' : w;
      tip.style.borderColor = rgba(s.rgb, 0.7);
      tip.style.display = 'block';
      var tw = tip.offsetWidth, th = tip.offsetHeight;
      var cx = canvas.offsetLeft, cy = canvas.offsetTop;
      var x = s.x + 14, y = s.y - th - 10;
      if (x + tw > W - 6) x = s.x - tw - 14;
      if (x < 6) x = 6;
      if (y < 6) y = s.y + 14;
      if (y + th > H - 6) y = H - th - 6;
      tip.style.left = (cx + x) + 'px';
      tip.style.top = (cy + y) + 'px';
    }
    function setHover(s) {
      if (s === hover) return;
      hover = s;
      canvas.style.cursor = s ? 'pointer' : 'default';
      showTip(s);
      poke();
    }
    function onMove(ev) { try { setHover(hit(ev)); } catch (e) { warn(e); } }
    function onLeave() { try { setHover(null); } catch (e) { warn(e); } }
    function onClick(ev) {
      try {
        var s = hit(ev);
        setHover(s);
        if (s && onSelect) onSelect(s.id);
      } catch (e) { warn(e); }
    }
    canvas.addEventListener('pointermove', onMove);
    canvas.addEventListener('pointerdown', onMove);
    canvas.addEventListener('pointerleave', onLeave);
    canvas.addEventListener('click', onClick);

    // Size, visibility and fonts.
    var ro = null, io = null, lastW = -1, lastH = -1;
    function resize() {
      try {
        var w = el.clientWidth, h = autoH ? -1 : el.clientHeight;
        if (w === lastW && h === lastH) return;
        lastW = w; lastH = h;
        layout();
        if (hover) showTip(hover);
        poke();
      } catch (e) { failed = true; warn(e); stop(); }
    }
    if (window.ResizeObserver) { ro = new ResizeObserver(resize); ro.observe(el); }
    else window.addEventListener('resize', resize);
    if (window.IntersectionObserver) {
      io = new IntersectionObserver(function (es) {
        onScreen = es.length ? es[es.length - 1].isIntersecting : true;
        sync();
      });
      io.observe(el);
    }
    document.addEventListener('visibilitychange', sync);
    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(function () {
        if (dead) return;
        try { buildBackground(); poke(); } catch (e) { warn(e); }
      });
    }

    layout();
    lastW = el.clientWidth; lastH = autoH ? -1 : el.clientHeight;
    sync();
    if (!running) safeDraw(reduced ? 4.2 : 0);

    return {
      destroy: function () {
        if (dead) return;
        dead = true;
        stop();
        try {
          if (ro) ro.disconnect(); else window.removeEventListener('resize', resize);
          if (io) io.disconnect();
          document.removeEventListener('visibilitychange', sync);
          canvas.removeEventListener('pointermove', onMove);
          canvas.removeEventListener('pointerdown', onMove);
          canvas.removeEventListener('pointerleave', onLeave);
          canvas.removeEventListener('click', onClick);
          if (canvas.parentNode) canvas.parentNode.removeChild(canvas);
          if (tip.parentNode) tip.parentNode.removeChild(tip);
          if (setPos) el.style.position = '';
        } catch (e) { warn(e); }
      },
      highlight: function (ids) {
        try {
          hiSet = ids && ids.length ? new Set(ids.map(String)) : null;
          poke();
        } catch (e) { warn(e); }
      }
    };
  }

  PD.constellation = { mount: mount };
})();
