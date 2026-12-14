/* snow.js: gentle snowfall over chosen stretches of an element, for "The road to the door".
   A canvas laid over `el` (which may be wider than the viewport, like the timeline inside
   its horizontal scroller) draws flakes only inside the x ranges opts.regions() returns,
   in el-local px: the winter weeks. Usage:
     PD.snow.mount(el, { regions: () => [[x0, x1], ...], zIndex: 1, seed })
       returns { destroy(), refresh() }  (refresh re-reads the regions).
   Pauses offscreen and when the tab is hidden; draws nothing when motion is reduced. */
(function () {
  'use strict';

  var PD = (window.PD = window.PD || {});
  var TAU = Math.PI * 2;
  var AREA_PER_FLAKE = 4000; // px² of region per flake
  var MAX_FLAKES = 1600;
  var MAX_CANVAS_PX = 16e6;  // device pixels; a very wide timeline drops its DPR to fit

  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }

  function mulberry32(a) {
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function noopApi() { return { destroy: function () {}, refresh: function () {} }; }

  function mount(el, opts) {
    try {
      return mountInner(el, opts || {});
    } catch (e) {
      try { console.warn('PD.snow: mount failed', e); } catch (_) {}
      return noopApi();
    }
  }

  function mountInner(el, opts) {
    if (!el || !el.appendChild) return noopApi();
    var reduced = !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
    if (reduced) return noopApi();

    var seed = typeof opts.seed === 'number' ? opts.seed | 0 : 1215;
    var regionsFn = typeof opts.regions === 'function' ? opts.regions : function () { return []; };

    var madeRelative = false;
    if (window.getComputedStyle(el).position === 'static') { el.style.position = 'relative'; madeRelative = true; }

    var canvas = document.createElement('canvas');
    canvas.setAttribute('aria-hidden', 'true');
    canvas.style.cssText = 'position:absolute;left:0;top:0;pointer-events:none;display:block;z-index:' +
      (isFinite(Number(opts.zIndex)) ? Number(opts.zIndex) : 1);
    el.appendChild(canvas);
    var ctx = canvas.getContext('2d');
    if (!ctx) { canvas.remove(); return noopApi(); }

    // One soft flake, drawn at every size.
    var sprite = document.createElement('canvas');
    sprite.width = sprite.height = 32;
    var sg = sprite.getContext('2d');
    var gr = sg.createRadialGradient(16, 16, 0, 16, 16, 16);
    gr.addColorStop(0, 'rgba(244,248,250,1)');
    gr.addColorStop(0.45, 'rgba(244,248,250,0.75)');
    gr.addColorStop(1, 'rgba(244,248,250,0)');
    sg.fillStyle = gr; sg.fillRect(0, 0, 32, 32);

    var W = 0, H = 0, dpr = 1, regions = [], flakes = [];
    var raf = 0, dead = false, warned = false, visible = true, last = 0, clock = 0;

    function readRegions() {
      var out = [], r = null;
      try { r = regionsFn(); } catch (e) { r = null; }
      if (!r || !r.length) return out;
      for (var i = 0; i < r.length; i++) {
        var a = r[i];
        if (!a || a.length < 2) continue;
        var x0 = Number(a[0]), x1 = Number(a[1]);
        if (!isFinite(x0) || !isFinite(x1)) continue;
        if (x1 < x0) { var tmp = x0; x0 = x1; x1 = tmp; }
        x0 = clamp(x0, 0, W); x1 = clamp(x1, 0, W);
        if (x1 - x0 >= 4) out.push([x0, x1]);
      }
      return out;
    }

    function build() {
      W = el.clientWidth; H = el.clientHeight;
      flakes = [];
      if (W < 4 || H < 4) { canvas.width = canvas.height = 1; return; }
      dpr = Math.min(2, window.devicePixelRatio || 1, 16000 / W, 16000 / H, Math.sqrt(MAX_CANVAS_PX / (W * H)));
      dpr = Math.max(0.25, dpr);
      canvas.width = Math.max(1, Math.round(W * dpr)); canvas.height = Math.max(1, Math.round(H * dpr));
      canvas.style.width = W + 'px'; canvas.style.height = H + 'px';
      regions = readRegions();
      var rnd = mulberry32(seed);
      var total = 0;
      for (var i = 0; i < regions.length; i++) total += (regions[i][1] - regions[i][0]) * H;
      var scale = total / AREA_PER_FLAKE > MAX_FLAKES ? MAX_FLAKES / (total / AREA_PER_FLAKE) : 1;
      for (i = 0; i < regions.length; i++) {
        var rg = regions[i], w = rg[1] - rg[0];
        var n = Math.round((w * H) / AREA_PER_FLAKE * scale);
        for (var k = 0; k < n; k++) {
          var tier = rnd() < 0.55 ? 0 : rnd() < 0.7 ? 1 : 2;
          flakes.push({
            r: i, x: rnd() * w, y: rnd() * (H + 20),
            d: [1.5, 2.3, 3.2][tier] * (0.85 + 0.3 * rnd()),
            v: 15 + 25 * (tier / 2 * 0.6 + 0.4 * rnd()),
            amp: [4, 7, 11][tier] * (0.6 + 0.8 * rnd()), fq: 0.12 + 0.28 * rnd(), ph: rnd() * TAU,
            a: 0.5 + 0.4 * rnd()
          });
        }
      }
    }

    function draw(t) {
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      // Clear only the bands that hold snow (plus the sway), not the whole wide canvas.
      for (var i = 0; i < regions.length; i++) {
        ctx.clearRect(regions[i][0] - 16, 0, regions[i][1] - regions[i][0] + 32, H);
      }
      for (i = 0; i < flakes.length; i++) {
        var f = flakes[i], rg = regions[f.r];
        if (!rg) continue;
        var w = rg[1] - rg[0];
        var fy = (f.y + f.v * t) % (H + 20) - 10;
        var lx = f.x + Math.sin(t * f.fq * TAU + f.ph) * f.amp;
        lx = ((lx % w) + w) % w;
        // Fade toward the region's edges so a winter week's snow has soft sides.
        var edge = Math.min(40, w * 0.2);
        var fade = Math.min(1, lx / edge, (w - lx) / edge);
        if (fade <= 0) continue;
        ctx.globalAlpha = f.a * fade * fade;
        ctx.drawImage(sprite, rg[0] + lx - f.d, fy - f.d, f.d * 2, f.d * 2);
      }
      ctx.globalAlpha = 1;
    }

    function fail(e) {
      dead = true;
      if (raf) { cancelAnimationFrame(raf); raf = 0; }
      if (!warned) { warned = true; try { console.warn('PD.snow: stopped after an error', e); } catch (_) {} }
    }

    function frame(now) {
      raf = 0;
      if (dead) return;
      try {
        var dt = Math.min(0.1, Math.max(0, (now - last) / 1000));
        last = now;
        clock += dt;
        if (flakes.length) draw(clock);
      } catch (e) { fail(e); return; }
      updateRunning();
    }

    function updateRunning() {
      var should = !dead && visible && !document.hidden && flakes.length > 0;
      if (should && !raf) { last = performance.now(); raf = requestAnimationFrame(frame); }
      else if (!should && raf) { cancelAnimationFrame(raf); raf = 0; }
    }

    function rebuild() {
      if (dead) return;
      try {
        build();
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        if (flakes.length) draw(clock);
      } catch (e) { fail(e); return; }
      updateRunning();
    }

    var ro = null, io = null;
    if (window.ResizeObserver) { ro = new ResizeObserver(rebuild); ro.observe(el); }
    else window.addEventListener('resize', rebuild);
    if (window.IntersectionObserver) {
      io = new IntersectionObserver(function (entries) {
        var en = entries[entries.length - 1];
        visible = !!(en && en.isIntersecting);
        updateRunning();
      });
      io.observe(el);
    }
    function onVisibility() { updateRunning(); }
    document.addEventListener('visibilitychange', onVisibility);

    rebuild();

    return {
      destroy: function () {
        dead = true;
        if (raf) { cancelAnimationFrame(raf); raf = 0; }
        try {
          if (ro) ro.disconnect(); else window.removeEventListener('resize', rebuild);
          if (io) io.disconnect();
          document.removeEventListener('visibilitychange', onVisibility);
          if (canvas.parentNode) canvas.parentNode.removeChild(canvas);
          if (madeRelative) el.style.position = '';
        } catch (_) {}
      },
      refresh: function () { rebuild(); }
    };
  }

  PD.snow = { mount: mount };
})();
