/* gnome.js: draws the game's own Gnome from a pre-rendered sprite sheet.
   The sheet and its notes (gnome/gnome_sprites.png, gnome/gnome_sprites.json) are rendered
   from assets/models/characters/gnome/gnome.glb by tools/blender/render_gnome_sprites.py:
   one row per clip (idle and run loop; "wave" is a one-shot hop of arrival), side-on and
   lit on his front. The notes' "facing" says which way the sheet faces (-1: screen-left);
   draw turns him to the facing asked for, whatever the sheet's.
   Usage: PD.gnome.ready.then(ok => ...); PD.gnome.draw(ctx, x, footY, heightPx, clip, t, facing)
   draws the clip's frame at t seconds with the feet at (x, footY) and the standing figure
   heightPx tall, facing screen-right (facing 1) or screen-left (-1). draw returns false (and draws nothing) until the
   sheet has loaded, and never throws. PD.gnome.meta holds the notes once loaded. */
(function () {
  'use strict';

  var PD = (window.PD = window.PD || {});
  var BASE = 'gnome/';

  var meta = null;
  var sheet = null;

  function loadImage(src) {
    return new Promise(function (resolve) {
      var img = new Image();
      img.onload = function () { resolve(img); };
      img.onerror = function () { resolve(null); };
      img.src = src;
    });
  }

  function loadMeta(src) {
    try {
      return fetch(src)
        .then(function (r) { return r.ok ? r.json() : null; })
        .catch(function () { return null; });
    } catch (e) {
      return Promise.resolve(null);
    }
  }

  var ready = Promise.all([loadMeta(BASE + 'gnome_sprites.json'), loadImage(BASE + 'gnome_sprites.png')])
    .then(function (both) {
      var m = both[0], img = both[1];
      if (!m || !img || !m.cell || !m.clips || !m.clips.idle) return false;
      meta = m;
      sheet = img;
      api.meta = m;
      return true;
    })
    .catch(function () { return false; });

  // The clip's entry, falling back to idle for a name the sheet does not have.
  function clipOf(name) {
    if (!meta) return null;
    return meta.clips[name] || meta.clips.idle || null;
  }

  // Seconds one pass of the clip takes (a one-shot holds its last frame after that).
  function duration(name) {
    var c = clipOf(name);
    if (!c) return 0;
    return c.loop ? c.frames / c.fps : (c.frames - 1) / c.fps;
  }

  function draw(ctx, x, footY, heightPx, clip, tSeconds, facing) {
    try {
      if (!meta || !sheet || !ctx) return false;
      var c = clipOf(clip);
      if (!c || !(heightPx > 0)) return false;
      var t = isFinite(tSeconds) && tSeconds > 0 ? tSeconds : 0;
      var i = Math.floor(t * c.fps);
      i = c.loop ? i % c.frames : Math.min(i, c.frames - 1);
      var cw = meta.cell[0], ch = meta.cell[1];
      var s = heightPx / (meta.charH || ch);
      var flip = (facing === -1 ? -1 : 1) * (meta.facing === -1 ? -1 : 1);
      ctx.save();
      try {
        ctx.translate(x, footY);
        ctx.scale(flip * s, s);
        ctx.drawImage(sheet, i * cw, c.row * ch, cw, ch, -meta.footX, -meta.footY, cw, ch);
      } finally {
        ctx.restore();
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  var api = { ready: ready, draw: draw, duration: duration, meta: null };
  PD.gnome = api;
})();
