(() => {
  "use strict";
  const storeId = document.body.dataset.storeId;
  window.storeStorageKey = (base, storageType = "local") => {
    const key = `${base}:store:${storeId}`;
    try {
      const storage = storageType === "session" ? window.sessionStorage : window.localStorage;
      if (document.body.dataset.legacyStore === "true" && storage.getItem(key) === null) {
        const old = storage.getItem(base);
        if (old !== null) {
          storage.setItem(key, old);
          storage.removeItem(base);
        }
      }
    } catch { /* The interface handles storage being unavailable. */ }
    return key;
  };
})();
