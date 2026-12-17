(() => {
  "use strict";

  const stateKey = window.storeStorageKey("store-home-state:v1", "session");
  const returnKey = window.storeStorageKey("store-home-return:v1", "session");
  const home = document.querySelector("[data-home-tab]");
  if (!home) return;
  const basePath = document.body.dataset.storeBasePath || "";
  const homePath = basePath || "/";
  const isHome = Boolean(document.querySelector(".catalog-section"));
  const readState = (key) => {
    try {
      const state = JSON.parse(sessionStorage.getItem(key) || "null");
      if (!state || typeof state.url !== "string" || !Number.isFinite(state.y) || state.y < 0) return null;
      const url = new URL(state.url, location.origin);
      if (url.origin !== location.origin || (url.pathname !== homePath && url.pathname !== basePath + "/")) return null;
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
    home.href = saved?.url || homePath;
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
      window.scrollTo({
        top: 0,
        behavior: window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth"
      });
      save();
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

// Keep a repeated link click from restarting an in-flight document request.
(() => {
  "use strict";

  let pendingUrl = null;
  window.addEventListener("pageshow", () => { pendingUrl = null; });
  window.addEventListener("click", (event) => {
    if (event.defaultPrevented || event.button !== 0 ||
        event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;

    const link = event.target.closest?.("a[href]");
    if (!link || link.hasAttribute("download") ||
        (link.target && link.target.toLowerCase() !== "_self")) return;

    const url = new URL(link.href, location.href);
    if (url.origin !== location.origin || !["http:", "https:"].includes(url.protocol)) return;
    // Hash links remain available, including while another page is loading.
    if (url.pathname === location.pathname && url.search === location.search &&
        (url.hash || link.getAttribute("href").startsWith("#"))) return;

    if (pendingUrl === url.href) {
      event.preventDefault();
      return;
    }
    pendingUrl = url.href;
  });
})();
