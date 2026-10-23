(() => {
  "use strict";

  // Retry only failed same-origin photos. Successful images stay in the HTTP
  // cache; no timestamp/query parameter is added to their permanent URLs.
  const attempts = new WeakMap();
  const pending = new WeakSet();
  const recover = (image) => {
    if (!(image instanceof HTMLImageElement) || pending.has(image)) return;
    const source = image.currentSrc || image.src;
    if (!source || new URL(source, location.href).origin !== location.origin) return;
    if (!navigator.onLine || !image.isConnected) return;
    const count = attempts.get(image) || 0;
    if (count >= 2) return;
    attempts.set(image, count + 1);
    pending.add(image);
    setTimeout(async () => {
      let failed = false;
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 8000);
      try {
        if (!image.isConnected || (image.currentSrc || image.src) !== source) return;
        const response = await fetch(source, { cache: "reload", credentials: "same-origin", signal: controller.signal });
        if (!response.ok || !response.headers.get("Content-Type")?.startsWith("image/")) {
          throw new Error("Photo is unavailable");
        }
        // Finish receiving the file before asking the image to use the warmed cache.
        await response.blob();
        if (image.isConnected && (image.currentSrc || image.src) === source) image.src = source;
      } catch {
        failed = true;
      } finally {
        clearTimeout(timeout);
        pending.delete(image);
      }
      if (failed) recover(image);
    }, count === 0 ? 400 : 1500);
  };
  const recoverFailed = () => {
    document.querySelectorAll("img").forEach((image) => {
      if (image.complete && image.naturalWidth === 0 && image.getAttribute("src")) {
        attempts.delete(image);
        recover(image);
      }
    });
  };
  document.addEventListener("error", (event) => recover(event.target), true);
  window.addEventListener("online", recoverFailed);
  window.addEventListener("pageshow", recoverFailed);
  recoverFailed();
})();
