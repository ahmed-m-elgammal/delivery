// mem0 viewer: drag to pan, pinch or wheel to zoom, double-tap to jump in.
// No dependencies. The SVG is already in the page; this only moves it.
(function () {
  var root = document.querySelector("[data-viewer]");
  if (!root) return;
  var vp = root.querySelector(".vp");
  var stage = root.querySelector(".stage");
  var pct = root.querySelector(".pct");
  var W = parseFloat(root.dataset.w);
  var H = parseFloat(root.dataset.h);
  var s = 1, tx = 0, ty = 0;
  var MIN = 0.05, MAX = 6;
  var fitted = true;

  function box() {
    var r = vp.getBoundingClientRect();
    return { w: r.width, h: r.height, left: r.left, top: r.top };
  }

  function clamp() {
    var b = box();
    var cw = W * s, ch = H * s;
    if (cw <= b.w) tx = (b.w - cw) / 2;
    else tx = Math.min(0, Math.max(b.w - cw, tx));
    if (ch <= b.h) ty = 0;
    else ty = Math.min(0, Math.max(b.h - ch, ty));
  }

  function apply() {
    stage.style.transform = "translate(" + tx + "px," + ty + "px) scale(" + s + ")";
    pct.textContent = Math.round(s * 100) + "%";
  }

  function fit() {
    var b = box();
    s = Math.max(MIN, Math.min(MAX, b.w / W));
    tx = 0; ty = 0; fitted = true;
    clamp(); apply();
  }

  function zoomAt(factor, cx, cy) {
    var ns = Math.max(MIN, Math.min(MAX, s * factor));
    if (ns === s) return;
    tx = cx - (cx - tx) * (ns / s);
    ty = cy - (cy - ty) * (ns / s);
    s = ns; fitted = false;
    clamp(); apply();
  }

  // ---- pointer: one finger drags, two pinch
  var pts = new Map();
  var pinch = null, moved = 0, last = null;

  vp.addEventListener("pointerdown", function (e) {
    vp.setPointerCapture(e.pointerId);
    pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
    moved = 0;
    if (pts.size === 2) pinch = dist();
    else last = { x: e.clientX, y: e.clientY };
  });

  vp.addEventListener("pointermove", function (e) {
    if (!pts.has(e.pointerId)) return;
    var prev = pts.get(e.pointerId);
    moved += Math.abs(e.clientX - prev.x) + Math.abs(e.clientY - prev.y);
    pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pts.size >= 2) {
      var d = dist();
      if (pinch) {
        var b = box();
        var c = center();
        zoomAt(d / pinch, c.x - b.left, c.y - b.top);
      }
      pinch = d;
      return;
    }
    if (last) {
      tx += e.clientX - last.x;
      ty += e.clientY - last.y;
      last = { x: e.clientX, y: e.clientY };
      fitted = false;
      clamp(); apply();
    }
  });

  function end(e) {
    pts.delete(e.pointerId);
    if (pts.size < 2) pinch = null;
    last = null;
    if (e.type === "pointerup" && moved < 8) tap(e);
  }
  vp.addEventListener("pointerup", end);
  vp.addEventListener("pointercancel", end);

  function dist() {
    var p = Array.from(pts.values());
    return Math.hypot(p[0].x - p[1].x, p[0].y - p[1].y);
  }
  function center() {
    var p = Array.from(pts.values());
    return { x: (p[0].x + p[1].x) / 2, y: (p[0].y + p[1].y) / 2 };
  }

  // ---- double tap: fit <-> 2.2x around the tap
  var lastTap = 0, lastPos = { x: 0, y: 0 };
  function tap(e) {
    var now = Date.now();
    if (now - lastTap < 320 && Math.hypot(e.clientX - lastPos.x, e.clientY - lastPos.y) < 32) {
      var b = box();
      if (s <= (b.w / W) * 1.35) zoomAt(2.6, e.clientX - b.left, e.clientY - b.top);
      else fit();
      lastTap = 0;
    } else {
      lastTap = now;
      lastPos = { x: e.clientX, y: e.clientY };
    }
  }

  // ---- wheel and trackpad
  vp.addEventListener("wheel", function (e) {
    e.preventDefault();
    var b = box();
    zoomAt(Math.exp(-e.deltaY * 0.0016), e.clientX - b.left, e.clientY - b.top);
  }, { passive: false });

  // ---- buttons
  root.addEventListener("click", function (e) {
    var act = e.target && e.target.getAttribute && e.target.getAttribute("data-act");
    if (!act) return;
    var b = box();
    if (act === "in") zoomAt(1.35, b.w / 2, b.h / 2);
    if (act === "out") zoomAt(1 / 1.35, b.w / 2, b.h / 2);
    if (act === "fit") fit();
  });

  // ---- keys, for a laptop
  document.addEventListener("keydown", function (e) {
    if (e.target && /input|textarea|select/i.test(e.target.tagName)) return;
    var b = box();
    if (e.key === "+" || e.key === "=") zoomAt(1.3, b.w / 2, b.h / 2);
    if (e.key === "-") zoomAt(1 / 1.3, b.w / 2, b.h / 2);
    if (e.key === "0") fit();
  });

  var t;
  window.addEventListener("resize", function () {
    clearTimeout(t);
    t = setTimeout(function () { if (fitted) fit(); else { clamp(); apply(); } }, 120);
  });

  fit();
})();
