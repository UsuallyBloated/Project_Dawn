/* Project Dawn schedule: the map view.
   The schedule drawn as a road across the game's real starting zone: the relief
   (map/relief.png, written by tools/schedule_map_data.py from the zone's own
   terrain, north up) and map/map.json (landmarks, roads and the route, in image
   pixels). Time runs along the route, from the town square out of the north gate,
   through the pass in the Greywood ridge to the north door: the road so far takes
   the first ~45% of it, the plan's weeks the rest. Sittings are footprints,
   server deploys small campfires, milestones banners, today a gnome, the door a
   glowing arch. Plain JS, no libraries; drag to pan, wheel or pinch to zoom.

   PD.map.mount(el, opts) -> { destroy(), setToday(isoDate) }
   opts: { plan: { historyFrom, planStart, door: {name, date}, today,
                   weeks: [{starts, title}], milestones: [{id, name, date}],
                   deploys: [{date, build, head}], log: [{date, head, i}] },
           onSelect(item) }   item: {kind: 'log', i} or {kind: 'milestone', id} */
(function () {
  'use strict';
  window.PD = window.PD || {};

  // ---- tuning -------------------------------------------------------------
  var HISTORY_SHARE = 0.45;   // of the route given to the road before the plan
  var MAX_DPR = 2;
  var MAX_ZOOM = 8;
  var FRAME_MS = 33;          // ~30 fps is plenty for fire and a breathing gnome
  var GNOME_PX = 30;
  var C = {
    bg: '#0b1716', surface: '#11201f', line: '#26403d', ink: '#e9efe9', muted: '#a3b5b0',
    dawn: '#ffb38a', rose: '#ff8a6b', teal: '#7fd4b8'
  };
  var MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  var DAY = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  var warned = false;
  function warn(e) {
    if (warned) return;
    warned = true;
    try { console.warn('PD.map:', e); } catch (_) { /* nothing to do */ }
  }
  function pd(s) {
    if (!s) return NaN;
    var a = String(s).slice(0, 10).split('-').map(Number);
    return new Date(a[0], a[1] - 1, a[2]).getTime();
  }
  function fdw(t) { var d = new Date(t); return DAY[d.getDay()] + ' ' + MON[d.getMonth()] + ' ' + d.getDate(); }
  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }

  function mount(el, opts) {
    opts = opts || {};
    var plan = opts.plan || {};
    var dead = false;
    var api = { destroy: destroy, setToday: setToday };
    if (!el) return api;

    var wrap, canvas, ctx, tip, ro = null, io = null;
    var data = null, img = null, route = null;
    var W = 0, H = 0, dpr = 1;
    var zoom = 1, ox = 0, oy = 0, s = 1;  // s: screen px per image px
    var visible = true, running = false, rafId = 0, lastFrame = 0, t0 = performance.now();
    var drawQueued = false;
    var hits = [];
    var hover = null;
    var pointers = new Map();
    var drag = null, pinch = null, engaged = false;
    var gnomeOK = false, gnomeAsked = false;
    var reduced = false, rmq = null;
    var T = null;   // derived time markers
    var doorMilestone = null;

    try {
      if (window.matchMedia) {
        rmq = window.matchMedia('(prefers-reduced-motion: reduce)');
        reduced = rmq.matches;
        if (rmq.addEventListener) rmq.addEventListener('change', onMotion);
      }
      if (getComputedStyle(el).position === 'static') el.style.position = 'relative';
      wrap = document.createElement('div');
      wrap.style.cssText = 'position:absolute;inset:0;overflow:hidden;border-radius:inherit';
      canvas = document.createElement('canvas');
      canvas.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;display:block;touch-action:pan-y;cursor:grab';
      canvas.setAttribute('role', 'img');
      canvas.setAttribute('aria-label', 'Map of the starting zone with the schedule drawn as a road from the town to the door');
      tip = document.createElement('div');
      tip.style.cssText = 'position:absolute;left:0;top:0;pointer-events:none;display:none;max-width:260px;padding:7px 10px;' +
        'background:' + C.surface + ';border:1px solid ' + C.line + ';border-radius:8px;color:' + C.ink + ';' +
        'font:13px/1.35 Inter,system-ui,sans-serif;box-shadow:0 6px 18px rgba(0,0,0,.45);z-index:3';
      wrap.appendChild(canvas);
      wrap.appendChild(tip);
      el.appendChild(wrap);
      ctx = canvas.getContext('2d');

      canvas.addEventListener('pointerdown', onDown);
      canvas.addEventListener('pointermove', onMove);
      canvas.addEventListener('pointerup', onUp);
      canvas.addEventListener('pointercancel', onCancel);
      canvas.addEventListener('pointerleave', onLeave);
      canvas.addEventListener('wheel', onWheel, { passive: false });
      canvas.addEventListener('dblclick', onDbl);
      document.addEventListener('visibilitychange', onVis);

      if (window.ResizeObserver) { ro = new ResizeObserver(resize); ro.observe(el); }
      else window.addEventListener('resize', resize);
      if (window.IntersectionObserver) {
        io = new IntersectionObserver(function (es) {
          visible = es.some(function (e) { return e.isIntersecting; });
          syncLoop();
        });
        io.observe(el);
      }
      resize();
      deriveTime();
      if (document.fonts && document.fonts.ready) document.fonts.ready.then(requestDraw, function () {});
      load();
    } catch (e) { warn(e); }
    return api;

    // ---- loading ----------------------------------------------------------
    function load() {
      var jp = fetch('map/map.json').then(function (r) {
        if (!r.ok) throw new Error('map.json ' + r.status);
        return r.json();
      });
      var ip = new Promise(function (res, rej) {
        var im = new Image();
        im.onload = function () { res(im); };
        im.onerror = function () { rej(new Error('relief.png did not load')); };
        im.src = 'map/relief.png';
      });
      Promise.all([jp, ip]).then(function (v) {
        if (dead) return;
        data = v[0]; img = v[1];
        buildRoute();
        fit();
        syncLoop();
        requestDraw();
      }).catch(warn);
    }

    function buildRoute() {
      var pts = (data.route || []).map(function (p) { return { x: p[0], y: p[1] }; });
      if (pts.length < 2) throw new Error('map.json has no route');
      var cum = [0];
      for (var i = 1; i < pts.length; i++) cum.push(cum[i - 1] + Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y));
      route = { pts: pts, cum: cum, len: cum[cum.length - 1] };
    }

    // A point at fraction u of the route, in image px, with its unit tangent.
    function at(u) {
      var r = route, d = clamp(u, 0, 1) * r.len, lo = 0, hi = r.cum.length - 1;
      while (hi - lo > 1) { var m = (lo + hi) >> 1; if (r.cum[m] <= d) lo = m; else hi = m; }
      var a = r.pts[lo], b = r.pts[hi], seg = r.cum[hi] - r.cum[lo] || 1, k = (d - r.cum[lo]) / seg;
      var tx = (b.x - a.x) / seg, ty = (b.y - a.y) / seg;
      return { x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k, tx: tx, ty: ty };
    }

    // ---- time along the route --------------------------------------------
    function deriveTime() {
      var logs = plan.log || [], weeks = plan.weeks || [], ms = plan.milestones || [];
      var dates = logs.map(function (l) { return pd(l.date); }).filter(isFinite);
      var hf = pd(plan.historyFrom);
      if (!isFinite(hf)) hf = dates.length ? Math.min.apply(null, dates) : NaN;
      var ps = pd(plan.planStart || (weeks[0] && weeks[0].starts));
      var dd = pd(plan.door && plan.door.date);
      if (!isFinite(dd) && weeks.length) dd = pd(weeks[weeks.length - 1].starts) + 6 * 864e5;
      if (!isFinite(dd) && ms.length) dd = Math.max.apply(null, ms.map(function (m) { return pd(m.date); }).filter(isFinite));
      if (!isFinite(ps)) ps = isFinite(hf) && isFinite(dd) ? hf + (dd - hf) * HISTORY_SHARE : Date.now();
      if (!isFinite(hf) || hf >= ps) hf = ps - 864e5;
      if (!isFinite(dd) || dd <= ps) dd = ps + 864e5;
      var today = pd(plan.today);
      if (!isFinite(today)) { var n = new Date(); today = new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime(); }
      T = { hf: hf, ps: ps, dd: dd, today: today };
    }

    function uOf(t) {
      if (t <= T.ps) return clamp(HISTORY_SHARE * (t - T.hf) / (T.ps - T.hf), 0, HISTORY_SHARE);
      return clamp(HISTORY_SHARE + (1 - HISTORY_SHARE) * (t - T.ps) / (T.dd - T.ps), HISTORY_SHARE, 1);
    }

    // ---- view -------------------------------------------------------------
    function resize() {
      if (dead) return;
      try {
        var w = el.clientWidth, h = el.clientHeight;
        if (!w || !h) return;
        dpr = Math.min(MAX_DPR, window.devicePixelRatio || 1);
        W = w; H = h;
        canvas.width = Math.round(w * dpr);
        canvas.height = Math.round(h * dpr);
        fit(true);
        requestDraw();
      } catch (e) { warn(e); }
    }

    function base() { return data ? Math.min(W / data.size[0], H / data.size[1]) * 0.97 : 1; }

    function fit(keep) {
      if (!data) return;
      if (!keep) { zoom = 1; ox = NaN; }
      var cx = isFinite(ox) ? (W / 2 - ox) / s : data.size[0] / 2, cy = isFinite(ox) ? (H / 2 - oy) / s : data.size[1] / 2;
      s = base() * zoom;
      ox = W / 2 - cx * s; oy = H / 2 - cy * s;
      clampView();
    }

    function clampView() {
      var iw = data.size[0] * s, ih = data.size[1] * s;
      ox = iw <= W ? (W - iw) / 2 : clamp(ox, W - iw, 0);
      oy = ih <= H ? (H - ih) / 2 : clamp(oy, H - ih, 0);
      canvas.style.touchAction = zoom > 1.01 ? 'none' : 'pan-y';
    }

    function zoomAt(f, sx, sy) {
      if (!data) return;
      var nz = clamp(zoom * f, 1, MAX_ZOOM);
      var ix = (sx - ox) / s, iy = (sy - oy) / s;
      zoom = nz; s = base() * zoom;
      ox = sx - ix * s; oy = sy - iy * s;
      clampView();
      requestDraw();
    }

    function X(x) { return ox + x * s; }
    function Y(y) { return oy + y * s; }

    // ---- loop ---------------------------------------------------------------
    function onMotion() { reduced = !!(rmq && rmq.matches); syncLoop(); requestDraw(); }
    function onVis() { syncLoop(); }

    function syncLoop() {
      var want = !dead && !!data && visible && !document.hidden && !reduced;
      if (want && !running) { running = true; lastFrame = 0; rafId = requestAnimationFrame(frame); }
      else if (!want && running) { running = false; cancelAnimationFrame(rafId); }
    }

    function frame(t) {
      if (!running) return;
      rafId = requestAnimationFrame(frame);
      if (t - lastFrame < FRAME_MS) return;
      lastFrame = t;
      draw();
    }

    function requestDraw() {
      if (drawQueued || dead) return;
      drawQueued = true;
      requestAnimationFrame(function () { drawQueued = false; if (!running) draw(); });
    }

    // ---- drawing ------------------------------------------------------------
    function draw() {
      if (dead || !ctx || !W) return;
      try {
        askGnome();
        var now = reduced ? 0 : (performance.now() - t0) / 1000;
        ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        ctx.fillStyle = C.bg;
        ctx.fillRect(0, 0, W, H);
        hits = [];
        if (!data || !img || !route) { drawLoading(); return; }
        ctx.imageSmoothingEnabled = true;
        ctx.drawImage(img, ox, oy, data.size[0] * s, data.size[1] * s);

        var placed = [];
        doorMilestone = null;
        var end = at(1);
        doorGlow(X(end.x), Y(end.y), now);
        var u0 = uOf(T.today);
        drawRoute(u0);
        drawWeeks();
        drawLogs(placed);
        drawDeploys(now, placed);
        var msLabels = drawMilestones(u0, placed);
        drawDoor(X(end.x), Y(end.y), now, placed);
        drawToday(u0, now, placed);
        msLabels.forEach(function (f) { f(); });
        drawLandmarks(placed);
        if (zoom <= 1.01 && W > 520) hint();
        if (hover) outline(hover);
      } catch (e) { warn(e); }
    }

    function drawLoading() {
      ctx.fillStyle = C.muted;
      ctx.font = '13px Inter,system-ui,sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText('Drawing the map...', W / 2, H / 2);
      ctx.textAlign = 'left';
    }

    function hint() {
      ctx.font = '12px Inter,system-ui,sans-serif';
      ctx.fillStyle = 'rgba(163,181,176,0.55)';
      ctx.textAlign = 'left';
      ctx.fillText('Drag to pan, scroll or pinch to zoom, double-click to reset', 12, H - 12);
    }

    // A piece of the route between two fractions, in screen px.
    function strokeBetween(ua, ub) {
      var r = route, da = ua * r.len, db = ub * r.len;
      var a = at(ua);
      ctx.beginPath();
      ctx.moveTo(X(a.x), Y(a.y));
      for (var i = 0; i < r.pts.length; i++) {
        if (r.cum[i] <= da) continue;
        if (r.cum[i] >= db) break;
        ctx.lineTo(X(r.pts[i].x), Y(r.pts[i].y));
      }
      var b = at(ub);
      ctx.lineTo(X(b.x), Y(b.y));
    }

    function drawRoute(u0) {
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      if (u0 < 1) {
        strokeBetween(u0, 1);
        ctx.setLineDash([1.5, 6]);
        ctx.strokeStyle = 'rgba(233,239,233,0.55)';
        ctx.lineWidth = 2;
        ctx.stroke();
        ctx.setLineDash([]);
      }
      if (u0 > 0) {
        strokeBetween(0, u0);
        ctx.strokeStyle = 'rgba(255,179,138,0.22)';
        ctx.lineWidth = 8;
        ctx.stroke();
        strokeBetween(0, u0);
        ctx.strokeStyle = C.dawn;
        ctx.lineWidth = 2.4;
        ctx.stroke();
      }
    }

    // Screen point at a date, nudged k steps along the route (for same-day items).
    function spot(t, k, stepPx) {
      var u = uOf(t) + (k ? k * stepPx / (route.len * s) : 0);
      var p = at(u);
      return { x: X(p.x), y: Y(p.y), tx: p.tx, ty: p.ty, nx: -p.ty, ny: p.tx, u: u };
    }

    function drawWeeks() {
      var weeks = plan.weeks || [];
      weeks.forEach(function (w, i) {
        var t = pd(w.starts);
        if (!isFinite(t)) return;
        var p = spot(t, 0, 0);
        ctx.strokeStyle = 'rgba(233,239,233,0.45)';
        ctx.lineWidth = 1.2;
        ctx.beginPath();
        ctx.moveTo(p.x - p.nx * 6, p.y - p.ny * 6);
        ctx.lineTo(p.x + p.nx * 6, p.y + p.ny * 6);
        ctx.stroke();
        hits.push({ x: p.x, y: p.y, r: 7, title: 'Week ' + (i + 1) + ', from ' + fdw(t), sub: w.title || '' });
      });
    }

    function groupIndex(list) {
      var seen = {};
      return list.map(function (x) { var k = String(x.date).slice(0, 10); seen[k] = (seen[k] || 0) + 1; return seen[k] - 1; });
    }

    function drawLogs(placed) {
      var logs = plan.log || [];
      var ks = groupIndex(logs);
      logs.forEach(function (l, j) {
        var t = pd(l.date);
        if (!isFinite(t)) return;
        var p = spot(t, ks[j], 9);
        var ang = Math.atan2(p.ty, p.tx) + Math.PI / 2;
        var past = t <= T.today;
        ctx.fillStyle = past ? '#fff1e4' : 'rgba(233,239,233,0.6)';
        ctx.strokeStyle = 'rgba(20,12,9,0.7)';
        ctx.lineWidth = 0.7;
        foot(p.x - p.nx * 3 - p.tx * 1.5, p.y - p.ny * 3 - p.ty * 1.5, ang);
        foot(p.x + p.nx * 3 + p.tx * 1.5, p.y + p.ny * 3 + p.ty * 1.5, ang);
        placed.push({ x: p.x - 6, y: p.y - 6, w: 12, h: 12 });
        var i = l.i != null ? l.i : j;
        hits.push({ x: p.x, y: p.y, r: 7, title: fdw(t) + ', a sitting', sub: l.head || '', select: { kind: 'log', i: i } });
      });
    }

    function foot(x, y, ang) {
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(ang);
      ctx.beginPath();
      ctx.ellipse(0, 0.6, 1.5, 2.3, 0, 0, Math.PI * 2);
      ctx.stroke();
      ctx.fill();
      ctx.beginPath();
      ctx.arc(0, -2.6, 1.0, 0, Math.PI * 2);
      ctx.stroke();
      ctx.fill();
      ctx.restore();
    }

    function drawDeploys(now, placed) {
      var deps = plan.deploys || [];
      var ks = groupIndex(deps);
      deps.forEach(function (d, j) {
        var t = pd(d.date);
        if (!isFinite(t)) return;
        var p = spot(t, ks[j], 10);
        var x = p.x + p.nx * 14, y = p.y + p.ny * 14;
        campfire(x, y, now, j);
        placed.push({ x: x - 6, y: y - 10, w: 12, h: 14 });
        hits.push({ x: x, y: y - 3, r: 8, title: fdw(t) + ', server ' + (d.build || '') + ' live', sub: d.head || '' });
      });
    }

    function campfire(x, y, now, seed) {
      var f = reduced ? 0.5 : 0.5 + 0.5 * Math.sin(now * 9 + seed * 1.7) * Math.sin(now * 5.3 + seed);
      var g = ctx.createRadialGradient(x, y - 2, 0, x, y - 2, 11 + f * 3);
      g.addColorStop(0, 'rgba(127,212,184,0.45)');
      g.addColorStop(0.5, 'rgba(255,179,138,0.18)');
      g.addColorStop(1, 'rgba(255,179,138,0)');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(x, y - 2, 14, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = '#5b3b2a';
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      ctx.moveTo(x - 3.5, y + 1.5); ctx.lineTo(x + 3.5, y - 0.5);
      ctx.moveTo(x + 3.5, y + 1.5); ctx.lineTo(x - 3.5, y - 0.5);
      ctx.stroke();
      var h = 5 + f * 2.5;
      ctx.fillStyle = C.rose;
      flame(x, y, 2.8, h);
      ctx.fillStyle = C.dawn;
      flame(x + (reduced ? 0 : Math.sin(now * 13 + seed) * 0.4), y, 1.6, h * 0.65);
      ctx.fillStyle = C.teal;
      ctx.beginPath(); ctx.arc(x, y + 2.4, 0.9, 0, Math.PI * 2); ctx.fill();
    }

    function flame(x, y, w, h) {
      ctx.beginPath();
      ctx.moveTo(x - w, y);
      ctx.quadraticCurveTo(x - w * 0.9, y - h * 0.55, x, y - h);
      ctx.quadraticCurveTo(x + w * 0.9, y - h * 0.55, x + w, y);
      ctx.closePath();
      ctx.fill();
    }

    function rectsHit(a, list) {
      for (var i = 0; i < list.length; i++) {
        var b = list[i];
        if (a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y) return true;
      }
      return false;
    }

    // Banners: poles and flags now, their labels after the gnome and the door
    // have claimed their space (returned as functions to run then).
    function drawMilestones(u0, placed) {
      var ms = (plan.milestones || []).slice().sort(function (a, b) { return String(a.date).localeCompare(String(b.date)); });
      var labels = [];
      var doorT = pd(plan.door && plan.door.date);
      ms.forEach(function (m, j) {
        var t = pd(m.date);
        if (!isFinite(t)) return;
        if (t === doorT && j === ms.length - 1) { doorMilestone = m; return; }
        var p = spot(t, 0, 0);
        var past = t <= T.today;
        var side = (j % 2 === 0) ? -1 : 1;
        var px = p.x + side * 5, py = p.y;
        var top = py - 24;
        ctx.strokeStyle = 'rgba(233,239,233,0.8)';
        ctx.lineWidth = 1.3;
        ctx.beginPath(); ctx.moveTo(px, py + 1); ctx.lineTo(px, top); ctx.stroke();
        ctx.fillStyle = past ? C.dawn : 'rgba(255,138,107,0.85)';
        ctx.beginPath();
        ctx.moveTo(px, top);
        ctx.lineTo(px + side * 13, top + 1);
        ctx.lineTo(px + side * 9, top + 5);
        ctx.lineTo(px + side * 13, top + 9);
        ctx.lineTo(px, top + 9);
        ctx.closePath();
        ctx.fill();
        placed.push({ x: Math.min(px, px + side * 13) - 1, y: top - 1, w: 15, h: 26 });
        var title = fdw(t);
        hits.push({ x: px + side * 6, y: top + 6, r: 11, title: title + ', milestone', sub: m.name || '', select: { kind: 'milestone', id: m.id } });
        labels.push(function () {
          ctx.font = '600 12px Inter,system-ui,sans-serif';
          var name = m.name || '';
          var w = Math.max(ctx.measureText(name).width, ctx.measureText(title).width) + 4;
          var tryPlace = function (sd) {
            var lx = sd > 0 ? px + 17 : px - 17 - w;
            var r = { x: lx, y: top - 3, w: w, h: 30 };
            if (r.x < 2 || r.x + r.w > W - 2 || r.y < 2 || r.y + r.h > H - 2 || rectsHit(r, placed)) return null;
            return r;
          };
          var r = tryPlace(side) || tryPlace(-side);
          if (!r) return;
          placed.push(r);
          ctx.textAlign = 'left';
          ctx.textBaseline = 'top';
          ctx.fillStyle = 'rgba(11,23,22,0.6)';
          roundRect(r.x - 4, r.y - 2, r.w + 8, r.h + 2, 5);
          ctx.fill();
          ctx.fillStyle = past ? C.dawn : C.rose;
          ctx.font = '500 11px Inter,system-ui,sans-serif';
          ctx.fillText(title, r.x, r.y);
          ctx.fillStyle = C.ink;
          ctx.font = '600 12px Inter,system-ui,sans-serif';
          ctx.fillText(name, r.x, r.y + 14);
          ctx.textBaseline = 'alphabetic';
        });
      });
      return labels;
    }

    function roundRect(x, y, w, h, r) {
      ctx.beginPath();
      ctx.moveTo(x + r, y);
      ctx.arcTo(x + w, y, x + w, y + h, r);
      ctx.arcTo(x + w, y + h, x, y + h, r);
      ctx.arcTo(x, y + h, x, y, r);
      ctx.arcTo(x, y, x + w, y, r);
      ctx.closePath();
    }

    function doorGlow(x, y, now) {
      var pulse = reduced ? 0.5 : 0.5 + 0.5 * Math.sin(now * 1.6);
      var R = 70 + 18 * pulse;
      var g = ctx.createRadialGradient(x, y, 0, x, y, R);
      g.addColorStop(0, 'rgba(255,179,138,' + (0.36 + 0.12 * pulse).toFixed(3) + ')');
      g.addColorStop(0.35, 'rgba(255,138,107,0.12)');
      g.addColorStop(1, 'rgba(255,138,107,0)');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(x, y, R, 0, Math.PI * 2); ctx.fill();
    }

    function drawDoor(x, y, now, placed) {
      var w = 16, h = 22, by = y + 4;
      var pulse = reduced ? 0.5 : 0.5 + 0.5 * Math.sin(now * 1.6);
      // the light in the doorway
      var g = ctx.createLinearGradient(0, by - h, 0, by);
      g.addColorStop(0, 'rgba(255,224,200,' + (0.75 + 0.2 * pulse).toFixed(3) + ')');
      g.addColorStop(1, 'rgba(255,138,107,0.9)');
      ctx.fillStyle = g;
      archPath(x, by, w - 5, h - 3);
      ctx.fill();
      ctx.strokeStyle = C.dawn;
      ctx.lineWidth = 2.2;
      archPath(x, by, w, h);
      ctx.stroke();
      ctx.strokeStyle = '#3a2620';
      ctx.lineWidth = 1;
      archPath(x, by, w + 2.5, h + 2.5);
      ctx.stroke();
      placed.push({ x: x - w / 2 - 3, y: by - h - 3, w: w + 6, h: h + 6 });
      var door = plan.door || {};
      var name = door.name || 'The door';
      var sub = isFinite(pd(door.date)) ? fdw(pd(door.date)) : '';
      hits.push({ x: x, y: by - h / 2, r: 14, title: sub ? sub + ', the door' : 'The door', sub: name + ' (the North door, beyond the Greywood)',
        select: doorMilestone ? { kind: 'milestone', id: doorMilestone.id } : null });
      ctx.font = '700 14px Cinzel,Georgia,serif';
      var tw = Math.max(ctx.measureText(name).width, 60);
      var lx = x + w / 2 + 10, ly = by - h - 2;
      var r = { x: lx, y: ly, w: tw, h: 32 };
      if (r.x + r.w > W - 4 || rectsHit(r, placed)) { r.x = x - w / 2 - 10 - tw; }
      if (r.x >= 2 && !rectsHit(r, placed)) {
        placed.push(r);
        ctx.textBaseline = 'top';
        ctx.textAlign = 'left';
        ctx.fillStyle = C.dawn;
        ctx.fillText(name, r.x, r.y);
        if (sub) {
          ctx.font = '12px Inter,system-ui,sans-serif';
          ctx.fillStyle = '#f3d6c4';
          ctx.fillText(sub, r.x, r.y + 18);
        }
        ctx.textBaseline = 'alphabetic';
      }
    }

    function archPath(x, by, w, h) {
      var r = w / 2;
      ctx.beginPath();
      ctx.moveTo(x - r, by);
      ctx.lineTo(x - r, by - h + r);
      ctx.arc(x, by - h + r, r, Math.PI, 0);
      ctx.lineTo(x + r, by);
    }

    function askGnome() {
      if (gnomeAsked) return;
      var g = window.PD && window.PD.gnome;
      if (!g || typeof g.draw !== 'function') return;
      gnomeAsked = true;
      Promise.resolve(g.ready === undefined ? true : g.ready).then(function (v) {
        gnomeOK = v === true;
        requestDraw();
      }, function () { gnomeOK = false; });
    }

    function drawToday(u0, now, placed) {
      var p = at(u0);
      var x = X(p.x), y = Y(p.y);
      var g = ctx.createRadialGradient(x, y - 12, 0, x, y - 12, 30);
      g.addColorStop(0, 'rgba(11,23,22,0.55)');
      g.addColorStop(0.45, 'rgba(255,179,138,0.28)');
      g.addColorStop(1, 'rgba(255,179,138,0)');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(x, y - 12, 30, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = 'rgba(0,0,0,0.35)';
      ctx.beginPath(); ctx.ellipse(x, y + 1, 7, 2.4, 0, 0, Math.PI * 2); ctx.fill();
      var facing = p.tx < -0.2 ? -1 : 1;
      var drew = false;
      if (gnomeOK) {
        try {
          ctx.save();
          drew = window.PD.gnome.draw(ctx, x, y, GNOME_PX, 'idle', now, facing) !== false;
          ctx.restore();
        } catch (e) { try { ctx.restore(); } catch (_) {} gnomeOK = false; warn(e); }
      }
      if (!drew) figure(x, y, now);
      placed.push({ x: x - 9, y: y - GNOME_PX - 4, w: 18, h: GNOME_PX + 6 });
      ctx.font = '600 11px Inter,system-ui,sans-serif';
      var lw = ctx.measureText('Today').width;
      var lr = { x: x - lw / 2, y: y - GNOME_PX - 18, w: lw, h: 13 };
      if (!rectsHit(lr, placed) && lr.y > 2) {
        placed.push(lr);
        ctx.fillStyle = C.dawn;
        ctx.textAlign = 'left';
        ctx.textBaseline = 'top';
        ctx.fillText('Today', lr.x, lr.y);
        ctx.textBaseline = 'alphabetic';
      }
      hits.push({ x: x, y: y - 12, r: 14, title: 'Today, ' + fdw(T.today), sub: 'Where the road has reached' });
    }

    // A small glowing gnome when PD.gnome is not there.
    function figure(x, y, now) {
      var bob = reduced ? 0 : Math.sin(now * 2.2) * 0.6;
      ctx.fillStyle = '#e9d6c4';
      ctx.beginPath(); ctx.ellipse(x, y - 7 + bob * 0.5, 4.2, 6, 0, 0, Math.PI * 2); ctx.fill();   // body
      ctx.fillStyle = '#f3e1d2';
      ctx.beginPath(); ctx.arc(x, y - 15 + bob, 3.2, 0, Math.PI * 2); ctx.fill();                  // head
      ctx.fillStyle = C.rose;
      ctx.beginPath();                                                                             // hat
      ctx.moveTo(x - 4, y - 16 + bob);
      ctx.lineTo(x + 4, y - 16 + bob);
      ctx.lineTo(x + 1.5, y - 27 + bob);
      ctx.closePath();
      ctx.fill();
      ctx.fillStyle = '#ffffff';
      ctx.beginPath(); ctx.arc(x, y - 13.5 + bob, 1.6, 0, Math.PI); ctx.fill();                   // beard
    }

    function drawLandmarks(placed) {
      var lms = (data.landmarks || []).slice().sort(function (a, b) { return (a.rank || 1) - (b.rank || 1); });
      ctx.textBaseline = 'middle';
      lms.forEach(function (l) {
        if ((l.rank || 1) > 1 && zoom < 1.6) return;
        var x = X(l.x), y = Y(l.y);
        if (x < -40 || y < -20 || x > W + 40 || y > H + 20) return;
        var col = l.kind === 'water' ? 'rgba(127,212,184,0.8)' : l.kind === 'town' ? C.dawn : 'rgba(233,239,233,0.6)';
        ctx.fillStyle = col;
        ctx.strokeStyle = col;
        ctx.lineWidth = 1;
        var nameFont = l.kind === 'town' ? '600 13px Cinzel,Georgia,serif' : (l.kind === 'peak' ? 'italic 11px Inter,system-ui,sans-serif' : '11px Inter,system-ui,sans-serif');
        if (l.kind === 'camp') { ctx.beginPath(); ctx.arc(x, y, 2.2, 0, Math.PI * 2); ctx.stroke(); }
        else if (l.kind === 'water') { ctx.beginPath(); ctx.arc(x, y, 1.6, 0, Math.PI * 2); ctx.fill(); }
        else if (l.kind === 'door' && l.name !== 'North door') { archPath(x, y + 3, 5, 7); ctx.stroke(); }
        else if (l.kind === 'pass') { ctx.beginPath(); ctx.moveTo(x - 4, y - 3); ctx.lineTo(x, y + 1); ctx.lineTo(x + 4, y - 3); ctx.stroke(); }
        if (l.kind === 'door' && l.name === 'North door') return;  // the arch says it
        ctx.font = nameFont;
        var tw = ctx.measureText(l.name).width;
        var cands = l.kind === 'town' ? [[-tw - 10, 0], [10, 0]] : [[6, 0], [-tw - 6, 0], [-tw / 2, -10], [-tw / 2, 10]];
        for (var i = 0; i < cands.length; i++) {
          var r = { x: x + cands[i][0], y: y + cands[i][1] - 7, w: tw, h: 14 };
          if (r.x < 2 || r.x + r.w > W - 2 || r.y < 2 || r.y + r.h > H - 2 || rectsHit(r, placed)) continue;
          placed.push(r);
          ctx.fillStyle = l.kind === 'town' ? C.dawn : l.kind === 'water' ? 'rgba(127,212,184,0.85)' : l.kind === 'peak' ? 'rgba(163,181,176,0.75)' : 'rgba(233,239,233,0.7)';
          ctx.textAlign = 'left';
          ctx.fillText(l.name, r.x, r.y + 7);
          break;
        }
      });
      ctx.textBaseline = 'alphabetic';
    }

    function outline(hh) {
      ctx.strokeStyle = 'rgba(255,224,200,0.9)';
      ctx.lineWidth = 1.5;
      ctx.beginPath(); ctx.arc(hh.x, hh.y, hh.r, 0, Math.PI * 2); ctx.stroke();
    }

    // ---- interaction ------------------------------------------------------
    function local(e) {
      var b = canvas.getBoundingClientRect();
      return { x: e.clientX - b.left, y: e.clientY - b.top };
    }

    function hitAt(p) {
      var best = null, bd = Infinity;
      for (var i = 0; i < hits.length; i++) {
        var h = hits[i], d = Math.hypot(h.x - p.x, h.y - p.y);
        if (d <= h.r + 3 && d < bd) { bd = d; best = h; }
      }
      return best;
    }

    function showTip(h, p) {
      if (!h) { tip.style.display = 'none'; return; }
      while (tip.firstChild) tip.removeChild(tip.firstChild);
      var a = document.createElement('div');
      a.style.cssText = 'color:' + C.dawn + ';font-weight:600;font-size:12px';
      a.textContent = h.title;
      tip.appendChild(a);
      if (h.sub) {
        var b = document.createElement('div');
        b.textContent = h.sub;
        tip.appendChild(b);
      }
      tip.style.display = 'block';
      var tw = tip.offsetWidth, th = tip.offsetHeight;
      var x = p.x + 14, y = p.y + 14;
      if (x + tw > W - 4) x = p.x - tw - 14;
      if (y + th > H - 4) y = p.y - th - 14;
      tip.style.transform = 'translate(' + Math.max(4, x) + 'px,' + Math.max(4, y) + 'px)';
    }

    function setHover(h, p) {
      if (h !== hover) { hover = h; requestDraw(); }
      showTip(h, p);
      canvas.style.cursor = drag && drag.moved ? 'grabbing' : h && h.select ? 'pointer' : 'grab';
    }

    function onDown(e) {
      try {
        engaged = true;
        var p = local(e);
        pointers.set(e.pointerId, p);
        if (pointers.size === 1) drag = { x: p.x, y: p.y, ox: ox, oy: oy, moved: false, id: e.pointerId };
        else if (pointers.size === 2) {
          var v = Array.from(pointers.values());
          pinch = { d: Math.hypot(v[0].x - v[1].x, v[0].y - v[1].y) || 1, zoom: zoom };
          if (drag) drag.moved = true;
        }
        if (canvas.setPointerCapture) canvas.setPointerCapture(e.pointerId);
      } catch (err) { warn(err); }
    }

    function onMove(e) {
      try {
        var p = local(e);
        if (pointers.has(e.pointerId)) pointers.set(e.pointerId, p);
        if (pinch && pointers.size >= 2) {
          var v = Array.from(pointers.values());
          var d = Math.hypot(v[0].x - v[1].x, v[0].y - v[1].y) || 1;
          var cx = (v[0].x + v[1].x) / 2, cy = (v[0].y + v[1].y) / 2;
          zoomAt((pinch.zoom * d / pinch.d) / zoom, cx, cy);
          e.preventDefault();
          return;
        }
        if (drag && pointers.has(e.pointerId)) {
          var dx = p.x - drag.x, dy = p.y - drag.y;
          if (!drag.moved && Math.hypot(dx, dy) > 4) drag.moved = true;
          if (drag.moved && data) {
            ox = drag.ox + dx; oy = drag.oy + dy;
            clampView();
            requestDraw();
            showTip(null);
            canvas.style.cursor = 'grabbing';
            return;
          }
        }
        if (!pointers.size || e.pointerType === 'mouse') setHover(hitAt(p), p);
      } catch (err) { warn(err); }
    }

    function onUp(e) {
      try {
        var p = local(e);
        var wasDrag = drag && drag.moved;
        pointers.delete(e.pointerId);
        if (pointers.size < 2) pinch = null;
        if (!pointers.size) {
          drag = null;
          if (!wasDrag) {
            var h = hitAt(p);
            if (e.pointerType !== 'mouse') setHover(h, p);
            if (h && h.select && typeof opts.onSelect === 'function') {
              try { opts.onSelect(h.select); } catch (err) { warn(err); }
            }
          }
          canvas.style.cursor = 'grab';
        }
      } catch (err) { warn(err); }
    }

    function onCancel(e) {
      pointers.delete(e.pointerId);
      if (pointers.size < 2) pinch = null;
      if (!pointers.size) drag = null;
    }

    function onLeave(e) {
      if (e.pointerType === 'mouse' && !pointers.size) { engaged = false; setHover(null, { x: 0, y: 0 }); }
    }

    function onWheel(e) {
      try {
        // Only once the map has been clicked (or with a trackpad pinch, which
        // arrives as ctrl+wheel), so scrolling the page past it still scrolls.
        if (!engaged && !e.ctrlKey) return;
        e.preventDefault();
        var p = local(e);
        var dy = e.deltaMode === 1 ? e.deltaY * 16 : e.deltaY;
        zoomAt(Math.exp(-dy * (e.ctrlKey ? 0.01 : 0.0018)), p.x, p.y);
      } catch (err) { warn(err); }
    }

    function onDbl() { fit(false); requestDraw(); }

    // ---- api --------------------------------------------------------------
    function setToday(iso) {
      try {
        plan.today = iso;
        deriveTime();
        requestDraw();
      } catch (e) { warn(e); }
    }

    function destroy() {
      if (dead) return;
      dead = true;
      running = false;
      try {
        cancelAnimationFrame(rafId);
        if (ro) ro.disconnect(); else window.removeEventListener('resize', resize);
        if (io) io.disconnect();
        document.removeEventListener('visibilitychange', onVis);
        if (rmq && rmq.removeEventListener) rmq.removeEventListener('change', onMotion);
        if (wrap && wrap.parentNode) wrap.parentNode.removeChild(wrap);
      } catch (e) { warn(e); }
    }
  }

  window.PD.map = { mount: mount };
})();
