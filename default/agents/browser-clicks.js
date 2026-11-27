// Yunagi: shows where the AI agent clicks in the AI browser (Playwright MCP --init-script).
// Only clicks: a ring and a dot at the point, the element framed for a moment.
(() => {
  if (window.__yunagiClicks) return;
  window.__yunagiClicks = true;
  const pink = "255,42,157";
  const mark = (css, ms) => {
    const el = document.createElement("div");
    el.style.cssText = "position:fixed;z-index:2147483647;pointer-events:none;border-radius:50%;" + css;
    document.documentElement.appendChild(el);
    setTimeout(() => el.remove(), ms);
    return el;
  };
  addEventListener("mousedown", e => {
    const x = e.clientX, y = e.clientY;
    const dot = mark(`left:${x}px;top:${y}px;width:14px;height:14px;margin:-7px 0 0 -7px;` +
      `background:rgba(${pink},.9);box-shadow:0 0 0 3px #fff,0 0 14px rgba(${pink},.9);transition:opacity .5s`, 2000);
    setTimeout(() => { dot.style.opacity = "0"; }, 1400);
    const ring = mark(`left:${x}px;top:${y}px;width:12px;height:12px;margin:-6px 0 0 -6px;` +
      `border:3px solid rgba(${pink},.95);transition:all .6s ease-out`, 700);
    requestAnimationFrame(() => requestAnimationFrame(() => {
      ring.style.width = ring.style.height = "64px";
      ring.style.margin = "-32px 0 0 -32px";
      ring.style.opacity = "0";
    }));
    const t = e.target;
    if (t && t.style) {
      const o = t.style.outline, f = t.style.outlineOffset;
      t.style.outline = `3px solid rgba(${pink},.9)`;
      t.style.outlineOffset = "2px";
      setTimeout(() => { t.style.outline = o; t.style.outlineOffset = f; }, 1200);
    }
  }, true);
})();
