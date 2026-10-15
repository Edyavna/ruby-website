(() => {
  "use strict";

  const stateKey = window.storeStorageKey("store-home-state:v1", "session");
  const returnKey = window.storeStorageKey("store-home-return:v1", "session");
  const home = document.querySelector("[data-home-tab]");
  if (!home) return;
  const isHome = Boolean(document.querySelector(".catalog-section"));
  const readState = (key) => {
    try {
      const state = JSON.parse(sessionStorage.getItem(key) || "null");
      if (!state || typeof state.url !== "string" || !Number.isFinite(state.y) || state.y < 0) return null;
      const url = new URL(state.url, location.origin);
      if (url.origin !== location.origin || url.pathname !== "/") return null;
      return { url: url.pathname + url.search, y: state.y };
    } catch { return null; }
  };
  const save = () => {
    if (!isHome) return;
    try {
      sessionStorage.setItem(stateKey, JSON.stringify({
        url: location.pathname + location.search,
        y: Math.max(0, window.scrollY)
      }));
    } catch { /* Ordinary links remain usable without storage. */ }
  };
  const updateLink = () => {
    const saved = readState(stateKey);
    home.href = saved?.url || "/";
  };
  if (isHome) {
    window.addEventListener("pagehide", save);
    // Capture the position before the browser starts navigation or restores history.
    document.addEventListener("click", (event) => {
      if (event.target.closest("a[href]") && event.button === 0) save();
    }, true);
  }
  updateLink();
  home.addEventListener("click", (event) => {
    if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    if (isHome) save();
    updateLink();
    const saved = readState(stateKey);
    if (isHome) {
      event.preventDefault();
      return;
    }
    try {
      if (saved) sessionStorage.setItem(returnKey, JSON.stringify(saved));
      else sessionStorage.removeItem(returnKey);
    } catch { /* URL parameters still work without scroll restoration. */ }
  });

  const pending = readState(returnKey);
  try { sessionStorage.removeItem(returnKey); } catch { /* Optional storage. */ }
  if (isHome && pending?.url === location.pathname + location.search) {
    let cancelled = false;
    const cancel = () => { cancelled = true; };
    ["wheel", "touchstart", "pointerdown", "keydown"].forEach((type) => {
      window.addEventListener(type, cancel, { once: true, passive: true });
    });
    const restore = () => {
      if (!cancelled) window.scrollTo({ top: pending.y, behavior: "instant" });
    };
    requestAnimationFrame(restore);
    // Repeat after assets settle, but never override a new user interaction.
    if (document.readyState !== "complete") window.addEventListener("load", restore, { once: true });
    document.fonts?.ready.then(restore);
  }
  window.addEventListener("pageshow", updateLink);
})();
