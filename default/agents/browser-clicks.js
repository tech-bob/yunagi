// Yunagi: shows where the AI agent clicks in the AI browser (Playwright MCP --init-script).
// Only clicks: a ring and a dot at the point, the element framed for a moment. A click that
// opens a new page shows again on that page (same site), since the old one is gone at once.
(() => {
  if (window.__yunagiClicks) return;
  window.__yunagiClicks = true;
  const pink = "255,42,157", key = "__yunagiClick";
  const mark = (css, ms) => {
    const el = document.createElement("div");
    el.style.cssText = "position:fixed;z-index:2147483647;pointer-events:none;border-radius:50%;" + css;
    document.documentElement.appendChild(el);
    setTimeout(() => el.remove(), ms);
    return el;
  };
  const show = (x, y) => {
    const dot = mark(`left:${x}px;top:${y}px;width:14px;height:14px;margin:-7px 0 0 -7px;` +
      `background:rgba(${pink},.9);box-shadow:0 0 0 3px #fff,0 0 14px rgba(${pink},.9);transition:opacity .6s`, 3600);
    setTimeout(() => { dot.style.opacity = "0"; }, 3000);
    const ring = mark(`left:${x}px;top:${y}px;width:12px;height:12px;margin:-6px 0 0 -6px;` +
      `border:3px solid rgba(${pink},.95);transition:all .9s ease-out`, 1000);
    requestAnimationFrame(() => requestAnimationFrame(() => {
      ring.style.width = ring.style.height = "72px";
      ring.style.margin = "-36px 0 0 -36px";
      ring.style.opacity = "0";
    }));
  };
  addEventListener("mousedown", e => {
    show(e.clientX, e.clientY);
    try { sessionStorage.setItem(key, JSON.stringify({ x: e.clientX, y: e.clientY, t: Date.now() })); } catch (_) {}
    const t = e.target;
    if (t && t.style) {
      const o = t.style.outline, f = t.style.outlineOffset;
      t.style.outline = `3px solid rgba(${pink},.9)`;
      t.style.outlineOffset = "2px";
      setTimeout(() => { t.style.outline = o; t.style.outlineOffset = f; }, 1500);
    }
  }, true);
  // The click that brought us here, if it was a moment ago
  const again = () => {
    try {
      const c = JSON.parse(sessionStorage.getItem(key) || "null");
      sessionStorage.removeItem(key);
      if (c && Date.now() - c.t < 4000) show(c.x, c.y);
    } catch (_) {}
  };
  if (document.readyState === "loading") addEventListener("DOMContentLoaded", again); else again();
})();
