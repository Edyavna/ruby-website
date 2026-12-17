(() => {
  "use strict";
  const basePath = document.body.dataset.storeBasePath || "";

  document.querySelectorAll("[data-dismiss-flash]").forEach((button) => {
    button.hidden = false;
    button.addEventListener("click", (event) => {
      button.closest("[data-flash]").remove();
      if (event.detail === 0) {
        const main = document.querySelector("#main-content");
        main.setAttribute("tabindex", "-1");
        main.focus({ preventScroll: true });
        main.addEventListener("blur", () => main.removeAttribute("tabindex"), { once: true });
      }
    });
  });

  const adminEntry = document.querySelector("[data-admin-entry]");
  const authCard = document.querySelector(".auth-card");
  const entryReducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  const entryEasing = getComputedStyle(document.documentElement).getPropertyValue("--ease-out").trim();
  const entryMarker = "admin-entry-animation";
  let adminEntryPending = false;
  let entryExitAnimation;

  adminEntry?.addEventListener("click", async (event) => {
    if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.detail === 0) return;
    const content = document.querySelector("#main-content");
    if (!content?.animate) return;
    event.preventDefault();
    if (adminEntryPending) return;
    adminEntryPending = true;
    try { sessionStorage.setItem(entryMarker, "true"); } catch { /* Navigation works without storage. */ }
    entryExitAnimation = content.animate(
      [{ opacity: 1 }, { opacity: 0 }],
      { duration: entryReducedMotion.matches ? 100 : 160, easing: entryEasing, fill: "forwards" }
    );
    try { await entryExitAnimation.finished; } catch { /* Always complete the requested navigation. */ }
    window.location.assign(adminEntry.href);
  });

  if (authCard?.animate) {
    let animateEntry = false;
    try {
      animateEntry = sessionStorage.getItem(entryMarker) === "true";
      sessionStorage.removeItem(entryMarker);
    } catch { /* The form stays visible when storage is unavailable. */ }
    if (animateEntry) {
      authCard.animate(
        [
          { opacity: 0, transform: entryReducedMotion.matches ? "none" : "translateY(8px)" },
          { opacity: 1, transform: "none" }
        ],
        { duration: entryReducedMotion.matches ? 150 : 250, easing: entryEasing }
      );
    }
  }
  window.addEventListener("pageshow", (event) => {
    if (event.persisted) {
      entryExitAnimation?.cancel();
      adminEntryPending = false;
    }
  });

  const favoriteKey = window.storeStorageKey("store-favorites:v1", "local");
  const favoritesPage = document.querySelector("[data-favorites-page]");
  const readFavorites = () => {
    const stored = JSON.parse(localStorage.getItem(favoriteKey) || "[]");
    return Array.isArray(stored) ? [...new Set(stored.map(String).filter((id) => /^\d+$/.test(id)))].slice(-500) : [];
  };
  let favorites = [];
  try { favorites = readFavorites(); } catch { /* Keep the storefront usable without storage. */ }

  let favoriteSync = Promise.resolve();
  const syncFavoriteLikes = () => {
    if (!favoritesPage && !document.querySelector("[data-favorite-id]")) return;
    favoriteSync = favoriteSync.catch(() => {}).then(async () => {
      const ids = readFavorites();
      const countIds = [...document.querySelectorAll("[data-favorite-id]:has([data-like-count])")].map((button) => button.dataset.favoriteId);
      const response = await fetch(`${basePath}/favorites/sync`, {
        method: "POST",
        credentials: "same-origin",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
        },
        body: JSON.stringify({ ids, count_ids: countIds })
      });
      if (!response.ok) throw new Error("Favorite statistics sync failed");
      if (response.status !== 204) {
        const data = await response.json();
        document.querySelectorAll("[data-favorite-id]").forEach((button) => {
          if (!Object.hasOwn(data.counts, button.dataset.favoriteId)) return;
          button.dataset.serverLikeCount = data.counts[button.dataset.favoriteId];
          button.dataset.serverLiked = String(data.selected.map(String).includes(button.dataset.favoriteId));
        });
        updateHearts();
      }
    }).catch(() => {
      // Local favorites remain available; retry synchronization on the next visit or change.
    });
  };

  const updateHearts = () => {
    document.querySelectorAll("[data-favorite-id]").forEach((button) => {
      const selected = favorites.includes(button.dataset.favoriteId);
      const count = button.querySelector("[data-like-count]");
      if (count) {
        const delta = button.dataset.countEditable === "false" ? 0 : Number(selected) - Number(button.dataset.serverLiked === "true");
        count.textContent = Math.max(0, Number(button.dataset.serverLikeCount) + delta);
      }
      button.hidden = false;
      button.setAttribute("aria-pressed", String(selected));
      button.setAttribute("aria-label", `${selected ? "Убрать из избранного" : "Добавить в избранное"}: ${button.dataset.productName}`);
    });
  };

  const favoritePreviewKey = window.storeStorageKey("store-favorites-preview:v1", "session");
  const favoritePreviewLifetime = 30 * 60 * 1000;
  let favoritePreviews = new Map();
  try {
    const saved = JSON.parse(sessionStorage.getItem(favoritePreviewKey) || "[]");
    if (Array.isArray(saved)) {
      favoritePreviews = new Map(saved.slice(-500).filter((entry) => entry &&
        /^\d+$/.test(entry.id) && typeof entry.html === "string" && entry.html.length < 20000 &&
        Number.isFinite(entry.at) && entry.at <= Date.now() && Date.now() - entry.at < favoritePreviewLifetime
      ).map((entry) => [entry.id, entry]));
    }
  } catch { /* A preview is optional when storage is unavailable or damaged. */ }

  // Cached markup is only a visual preview. Rebuild it through a small allowlist
  // so edited browser storage cannot introduce scripts, event handlers or remote URLs.
  const previewCard = (entry) => {
    const template = document.createElement("template");
    template.innerHTML = entry.html;
    const allowedTags = new Set(["ARTICLE", "DIV", "A", "IMG", "SPAN", "H3", "P", "BUTTON", "SVG", "PATH"]);
    const allowedAttributes = new Set(["class", "type", "hidden", "alt", "loading", "decoding",
      "width", "height", "viewbox", "d", "fill", "stroke", "stroke-width", "stroke-linejoin"]);
    for (const element of template.content.querySelectorAll("*")) {
      if (!allowedTags.has(element.tagName.toUpperCase())) { element.remove(); continue; }
      for (const attribute of [...element.attributes]) {
        const name = attribute.name.toLowerCase();
        if (name === "href" || name === "src") {
          try {
            const url = new URL(attribute.value, location.href);
            const validPath = name === "href" ? url.pathname.startsWith(basePath + "/") &&
              /^\/(products|archive)\/\d+$/.test(url.pathname.slice(basePath.length)) :
              url.pathname.startsWith("/rails/active_storage/blobs/proxy/") || url.pathname.startsWith("/images/");
            if (url.origin !== location.origin || !validPath) element.removeAttribute(attribute.name);
          } catch { element.removeAttribute(attribute.name); }
        } else if (!allowedAttributes.has(name) && !name.startsWith("data-") && !name.startsWith("aria-")) {
          element.removeAttribute(attribute.name);
        }
      }
    }
    const card = template.content.querySelector("article[data-favorite-card]");
    return card?.dataset.favoriteCard === entry.id ? card : null;
  };
  const saveFavoritePreviews = () => {
    try {
      let entries = [...favoritePreviews.values()].filter((entry) => Date.now() - entry.at < favoritePreviewLifetime).slice(-500);
      while (entries.length && JSON.stringify(entries).length > 1000000) entries.shift();
      favoritePreviews = new Map(entries.map((entry) => [entry.id, entry]));
      sessionStorage.setItem(favoritePreviewKey, JSON.stringify(entries));
    } catch { /* Favorites themselves are still stored in localStorage. */ }
  };
  const rememberFavoriteCards = (root = document) => {
    root.querySelectorAll("[data-favorite-card]").forEach((card) => {
      const id = card.dataset.favoriteCard;
      if (favorites.includes(id)) favoritePreviews.set(id, { id, html: card.outerHTML, at: Date.now() });
    });
    saveFavoritePreviews();
  };
  const renderFavorites = (cards, confirmed = false) => {
    const content = favoritesPage.querySelector("[data-favorites-content]");
    if (cards.length) {
      let grid = content.querySelector(".product-grid");
      if (!grid) {
        grid = document.createElement("div");
        grid.className = "product-grid";
        content.replaceChildren(grid);
      }
      const existing = new Map([...grid.children].map((card) => [card.dataset.favoriteCard, card]));
      const retained = new Set();
      cards.forEach((next, index) => {
        const previous = existing.get(next.dataset.favoriteCard);
        let card = next;
        if (previous?.isEqualNode(next)) card = previous;
        else if (previous) {
          const oldImage = previous.querySelector("img");
          const newImage = next.querySelector("img");
          if (oldImage && newImage && oldImage.src === newImage.src) newImage.replaceWith(oldImage);
          previous.replaceWith(next);
        }
        retained.add(card);
        if (grid.children[index] !== card) grid.insertBefore(card, grid.children[index] || null);
      });
      [...grid.children].forEach((card) => { if (!retained.has(card)) card.remove(); });
    } else if (confirmed || favorites.length === 0) {
      if (!content.querySelector(".favorites-empty")) {
        content.replaceChildren(favoritesPage.querySelector("[data-favorites-empty]").content.cloneNode(true));
      }
    } else content.replaceChildren();
    favoritesPage.querySelector("[data-favorites-count]").textContent =
      cards.length || confirmed || favorites.length === 0 ? `${cards.length} сохранено` : "";
    updateHearts();
  };
  const restoreFavoriteCards = () => {
    if (!favoritesPage) return;
    const current = new Map([...favoritesPage.querySelectorAll("[data-favorite-card]")].map((card) => [card.dataset.favoriteCard, card]));
    const cards = [...favorites].reverse().map((id) => current.get(id) ||
      (favoritePreviews.has(id) ? previewCard(favoritePreviews.get(id)) : null)).filter(Boolean);
    renderFavorites(cards);
  };

  let favoritesRequest = 0;
  const loadFavorites = async () => {
    if (!favoritesPage) return;
    const request = ++favoritesRequest;
    const content = favoritesPage.querySelector("[data-favorites-content]");
    const message = favoritesPage.querySelector("[data-favorites-message]");
    restoreFavoriteCards();
    message.textContent = "";
    if (favorites.length === 0) { content.removeAttribute("aria-busy"); return; }
    const requestedIds = [...favorites];
    const query = new URLSearchParams({ fragment: "1" });
    favorites.forEach((id) => query.append("ids[]", id));
    content.setAttribute("aria-busy", "true");
    try {
      const response = await fetch(`${basePath}/favorites?${query}`, { credentials: "same-origin" });
      if (!response.ok) throw new Error("Favorites request failed");
      const html = await response.text();
      if (request !== favoritesRequest) return;
      const fragment = document.createElement("template");
      fragment.innerHTML = html;
      if (!fragment.content.querySelector(".product-grid, .favorites-empty")) throw new Error("Invalid favorites response");
      const cards = [...fragment.content.querySelectorAll("[data-favorite-card]")]
        .filter((card) => favorites.includes(card.dataset.favoriteCard));
      requestedIds.forEach((id) => favoritePreviews.delete(id));
      renderFavorites(cards, true);
      rememberFavoriteCards(content);
      message.textContent = "";
      updateHearts();
    } catch {
      if (request === favoritesRequest) message.textContent = "Не удалось загрузить избранное. Обновите страницу.";
    } finally {
      if (request === favoritesRequest) content.removeAttribute("aria-busy");
    }
  };

  document.addEventListener("click", (event) => {
    const button = event.target.closest("[data-favorite-id]");
    if (!button) return;
    const id = button.dataset.favoriteId;
    try {
      favorites = readFavorites();
      const next = favorites.includes(id) ? favorites.filter((value) => value !== id) : [...favorites, id].slice(-500);
      localStorage.setItem(favoriteKey, JSON.stringify(next));
      favorites = next;
      rememberFavoriteCards();
      if (!next.includes(id)) {
        favoritePreviews.delete(id);
        saveFavoritePreviews();
      }
      syncFavoriteLikes();
      updateHearts();
      if (favoritesPage) {
        const card = button.closest("[data-favorite-card]");
        const neighbor = card?.nextElementSibling || card?.previousElementSibling;
        card?.remove();
        (neighbor?.querySelector("[data-favorite-id]") || favoritesPage.querySelector("h1"))?.focus();
        loadFavorites();
      }
    } catch {
      window.alert("Не удалось сохранить избранное. Разрешите хранение данных сайта в браузере.");
    }
  });
  window.addEventListener("storage", (event) => {
    if (event.key !== favoriteKey && event.key !== null) return;
    try { favorites = readFavorites(); } catch { favorites = []; }
    updateHearts();
    loadFavorites();
    syncFavoriteLikes();
  });
  window.addEventListener("pageshow", () => {
    try { favorites = readFavorites(); } catch { favorites = []; }
    updateHearts();
    loadFavorites();
    syncFavoriteLikes();
  });
  rememberFavoriteCards();
  restoreFavoriteCards();
  updateHearts();

  const heroCarousel = document.querySelector("[data-hero-carousel]");
  if (heroCarousel) {
    const slides = [...heroCarousel.querySelectorAll("[data-hero-slide]")];
    const details = [...document.querySelectorAll("[data-hero-detail]")];
    const playback = heroCarousel.querySelector("[data-hero-playback]");
    const caption = heroCarousel.querySelector("[data-hero-caption]");
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
    let current = 0;
    let paused = reducedMotion.matches;
    let timer;

    const updatePlayback = () => {
      playback.setAttribute("aria-pressed", String(paused));
      playback.setAttribute("aria-label", paused ? "Продолжить смену фото" : "Приостановить смену фото");
      playback.firstElementChild.textContent = paused ? "▷" : "Ⅱ";
    };

    const schedule = () => {
      window.clearTimeout(timer);
      if (paused || document.hidden || slides.length < 2) return;
      timer = window.setTimeout(() => {
        const next = (current + 1) % slides.length;
        const photo = slides[next];
        if (photo.complete && photo.naturalWidth > 0) {
          current = next;
          slides.forEach((slide, index) => {
            slide.classList.toggle("is-active", index === current);
            slide.setAttribute("aria-hidden", String(index !== current));
          });
          details.forEach((detail, index) => detail.classList.toggle("is-active", index === current));
          caption.textContent = [String(current + 1).padStart(2, "0"), caption.dataset.caption].filter(Boolean).join(" / ");
        }
        schedule();
      }, 5000);
    };

    playback.hidden = slides.length < 2;
    playback.addEventListener("click", () => {
      paused = !paused;
      updatePlayback();
      schedule();
    });
    document.addEventListener("visibilitychange", schedule);
    reducedMotion.addEventListener("change", () => {
      paused = reducedMotion.matches;
      updatePlayback();
      schedule();
    });
    updatePlayback();
    schedule();
  }

  const storeMenu = document.querySelector("#store-menu");
  const storeMenuTrigger = document.querySelector("[data-open-store-menu]");

  if (storeMenu && storeMenuTrigger && typeof storeMenu.showModal === "function") {
    let scrollPosition = 0;
    storeMenuTrigger.setAttribute("role", "button");
    storeMenuTrigger.setAttribute("aria-haspopup", "dialog");
    storeMenuTrigger.setAttribute("aria-controls", "store-menu");
    storeMenuTrigger.setAttribute("aria-expanded", "false");

    storeMenuTrigger.addEventListener("click", (event) => {
      event.preventDefault();
      scrollPosition = window.scrollY;
      storeMenu.classList.toggle("instant-menu", event.detail === 0);
      storeMenu.showModal();
      document.body.style.top = `-${scrollPosition}px`;
      document.body.classList.add("store-menu-open");
      storeMenuTrigger.setAttribute("aria-expanded", "true");
    });

    storeMenuTrigger.addEventListener("keydown", (event) => {
      if (event.key === " ") {
        event.preventDefault();
        storeMenuTrigger.click();
      }
    });

    storeMenu.querySelector("[data-close-store-menu]").addEventListener("click", (event) => {
      storeMenu.classList.toggle("instant-menu", event.detail === 0);
      storeMenu.close();
    });
    storeMenu.addEventListener("cancel", () => storeMenu.classList.add("instant-menu"));

    const unlockPage = () => {
      if (!document.body.classList.contains("store-menu-open")) return;
      document.body.classList.remove("store-menu-open");
      document.body.style.top = "";
      window.scrollTo({ top: scrollPosition, behavior: "instant" });
      storeMenuTrigger.setAttribute("aria-expanded", "false");
    };

    storeMenu.addEventListener("close", () => {
      unlockPage();
      storeMenuTrigger.focus({ preventScroll: true });
    });

    // Close before navigation so Back never restores a locked page or an open menu.
    storeMenu.querySelectorAll("a").forEach((link) => {
      link.addEventListener("click", () => {
        storeMenu.classList.add("instant-menu");
        storeMenu.close();
        unlockPage();
      });
    });
    window.addEventListener("pageshow", (event) => {
      if (event.persisted) {
        storeMenu.close();
        unlockPage();
      }
    });
  }

  const filterDialog = document.querySelector("#filter-dialog");
  const filterPanel = document.querySelector("[data-filter-panel]");
  const filterTrigger = document.querySelector("[data-open-filters]");

  if (filterDialog && filterPanel && filterTrigger && typeof filterDialog.showModal === "function") {
    const form = filterPanel.querySelector("form");
    const slot = filterDialog.querySelector("[data-filter-slot]");
    document.documentElement.classList.add("enhanced-filters");
    filterTrigger.hidden = false;

    filterTrigger.addEventListener("click", () => {
      slot.append(form);
      filterDialog.showModal();
      document.body.classList.add("dialog-open");
    });

    filterDialog.querySelector("[data-close-filters]").addEventListener("click", () => {
      filterDialog.close();
    });

    filterDialog.addEventListener("click", (event) => {
      if (event.target !== filterDialog) return;
      const bounds = filterDialog.getBoundingClientRect();
      if (event.clientX < bounds.left || event.clientX > bounds.right ||
          event.clientY < bounds.top || event.clientY > bounds.bottom) {
        filterDialog.close();
      }
    });

    filterDialog.addEventListener("close", async () => {
      // Keep the form and scroll lock until the dialog's exit has finished.
      const animations = filterDialog.getAnimations({ subtree: true });
      await Promise.allSettled(animations.map((animation) => animation.finished));
      if (filterDialog.open) return;
      filterPanel.append(form);
      document.body.classList.remove("dialog-open");
      filterTrigger.focus({ preventScroll: true });
    });


  }

  document.querySelectorAll("[data-price-filter]").forEach((group) => {
    const inputs = ["min", "max"].map((key) => group.querySelector(`[data-price-input="${key}"]`));
    const sync = () => {
      const reversed = inputs.every((input) => input.value !== "") &&
        Number(inputs[0].value) > Number(inputs[1].value);
      inputs[1].setCustomValidity(reversed ? "Цена «До» должна быть не меньше цены «От»" : "");
    };

    inputs.forEach((input) => input.addEventListener("input", sync));
    sync();
  });

  document.querySelectorAll("[data-sort-picker]").forEach((picker) => {
    const menu = picker.querySelector("[data-sort-menu]");
    if (typeof menu.showPopover !== "function") return;

    const trigger = picker.querySelector("[data-sort-trigger]");
    const form = picker.closest("form");
    const nativeSelect = form.querySelector("[data-sort-native]");
    const options = [...menu.querySelectorAll(".sort-option")];
    let keyboardOpen = false;

    // Keep the Rails GET form and native fallback; only replace its visible control.
    nativeSelect.hidden = true;
    nativeSelect.disabled = true;
    form.querySelector("[data-sort-native-label]").hidden = true;
    picker.hidden = false;

    const positionMenu = () => {
      const bounds = trigger.getBoundingClientRect();
      const viewport = window.visualViewport;
      const leftEdge = (viewport?.offsetLeft || 0) + 16;
      const topEdge = (viewport?.offsetTop || 0) + 16;
      const rightEdge = leftEdge + (viewport?.width || window.innerWidth) - 32;
      const bottomEdge = topEdge + (viewport?.height || window.innerHeight) - 32;
      const width = menu.offsetWidth;
      const height = menu.offsetHeight;
      const below = bounds.bottom + 8;
      const above = below + height > bottomEdge && bounds.top - height - 8 >= topEdge;
      menu.style.left = `${Math.max(leftEdge, Math.min(bounds.right - width, rightEdge - width))}px`;
      menu.style.top = `${above ? bounds.top - height - 8 : Math.max(topEdge, Math.min(below, bottomEdge - height))}px`;
      menu.style.transformOrigin = above ? "bottom right" : "top right";
    };

    const focusOption = (index) => {
      options.forEach((option, position) => { option.tabIndex = position === index ? 0 : -1; });
      options[index].focus({ preventScroll: true });
    };

    trigger.addEventListener("click", (event) => {
      keyboardOpen = event.detail === 0;
    });

    trigger.addEventListener("keydown", (event) => {
      if (!["ArrowDown", "ArrowUp"].includes(event.key)) return;
      event.preventDefault();
      keyboardOpen = true;
      menu.showPopover();
      focusOption(event.key === "ArrowUp" ? options.length - 1 : 0);
    });

    menu.addEventListener("beforetoggle", (event) => {
      if (event.newState === "open") {
        menu.classList.toggle("is-instant", keyboardOpen);
        const index = options.findIndex((option) => option.getAttribute("aria-checked") === "true");
        options.forEach((option, position) => { option.tabIndex = position === index ? 0 : -1; });
        requestAnimationFrame(() => {
          if (menu.matches(":popover-open")) positionMenu();
        });
      }
    });

    menu.addEventListener("toggle", () => {
      const open = menu.matches(":popover-open");
      trigger.setAttribute("aria-expanded", String(open));
      if (open) {
        positionMenu();
        if (!menu.contains(document.activeElement)) {
          focusOption(Math.max(0, options.findIndex((option) => option.getAttribute("aria-checked") === "true")));
        }
      }
    });

    menu.addEventListener("keydown", (event) => {
      const index = options.indexOf(document.activeElement);
      let next;
      if (event.key === "ArrowDown") next = (index + 1) % options.length;
      if (event.key === "ArrowUp") next = (index - 1 + options.length) % options.length;
      if (event.key === "Home") next = 0;
      if (event.key === "End") next = options.length - 1;
      if (next !== undefined) {
        event.preventDefault();
        focusOption(next);
      }
      if (event.key === "Escape") {
        event.preventDefault();
        menu.hidePopover();
        trigger.focus({ preventScroll: true });
      }
    });

    picker.addEventListener("focusout", (event) => {
      // During pointer focus changes activeElement can briefly be the body.
      // Use the actual destination so the trigger's native toggle closes once.
      if (event.relatedTarget && !picker.contains(event.relatedTarget) && menu.matches(":popover-open")) {
        menu.hidePopover();
      }
    });

    const reposition = () => {
      if (menu.matches(":popover-open")) positionMenu();
    };
    window.addEventListener("resize", reposition);
    window.addEventListener("scroll", reposition, { capture: true, passive: true });
    window.visualViewport?.addEventListener("resize", reposition);
    window.visualViewport?.addEventListener("scroll", reposition);
  });

  document.querySelectorAll("[data-auto-submit]").forEach((select) => {
    select.addEventListener("change", () => select.form.requestSubmit());
  });

  const statisticsPage = document.querySelector("[data-statistics-page]");
  if (statisticsPage) {
    const periods = statisticsPage.querySelector("[data-statistics-periods]");
    const periodLinks = [...periods.querySelectorAll("a")];
    const metricForm = statisticsPage.querySelector(".statistics-metric-form");
    const metricTrigger = metricForm.querySelector("[data-sort-trigger]");
    const metricMenu = metricForm.querySelector("[data-sort-menu]");
    const status = statisticsPage.querySelector("[data-statistics-status]");
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
    const highlight = document.createElement("div");
    highlight.className = "statistics-period-highlight";
    highlight.setAttribute("aria-hidden", "true");
    periodLinks.forEach((link) => {
      const label = document.createElement("span");
      label.textContent = link.textContent;
      highlight.append(label);
    });
    periods.append(highlight);
    periods.classList.add("is-enhanced");
    let selectedUrl = new URL(location.href);
    let committedUrl = new URL(location.href);
    let pendingRequest;
    let requestVersion = 0;

    const applySelection = (url, instant = false) => {
      const days = url.searchParams.get("days") || "30";
      const metric = url.searchParams.get("metric") === "likes" ? "likes" : "views";
      const index = Math.max(0, periodLinks.findIndex((link) => new URL(link.href).searchParams.get("days") === days));
      highlight.classList.toggle("is-instant", instant || reducedMotion.matches);
      const selectedBounds = periodLinks[index].getBoundingClientRect();
      const highlightBounds = highlight.getBoundingClientRect();
      const left = Math.max(0, selectedBounds.left - highlightBounds.left);
      const right = Math.max(0, highlightBounds.right - selectedBounds.right);
      highlight.style.clipPath = `inset(0 ${right}px 0 ${left}px round 8px)`;
      periodLinks.forEach((link, position) => {
        link.classList.toggle("active", position === index);
        if (position === index) link.setAttribute("aria-current", "page");
        else link.removeAttribute("aria-current");
        const destination = new URL(link.href);
        destination.searchParams.set("metric", metric);
        link.href = destination.href;
      });
      metricForm.querySelector('[name="days"]').value = days;
      metricForm.querySelector("[data-sort-native]").value = metric;
      metricForm.querySelectorAll(".sort-option").forEach((option) => {
        option.setAttribute("aria-checked", String(option.value === metric));
      });
      metricTrigger.querySelector("span").textContent = metric === "likes" ? "Лайки по товарам" : "Открытия по товарам";
    };

    const updateStatistics = async (url, instant = false, fromHistory = false) => {
      selectedUrl = url;
      const version = ++requestVersion;
      pendingRequest?.abort();
      pendingRequest = new AbortController();
      applySelection(url, instant);
      statisticsPage.setAttribute("aria-busy", "true");
      status.textContent = "Обновляем статистику…";
      try {
        const response = await fetch(url.href, { credentials: "same-origin", signal: pendingRequest.signal });
        if (!response.ok) throw new Error("Statistics request failed");
        const documentNext = new DOMParser().parseFromString(await response.text(), "text/html");
        const pageNext = documentNext.querySelector("[data-statistics-page]");
        if (!pageNext) throw new Error("Statistics page unavailable");
        if (version !== requestVersion) return;
        const position = { x: window.scrollX, y: window.scrollY };
        // Keep enough page height to preserve the viewport when the new graph is shorter.
        statisticsPage.style.minHeight = `${statisticsPage.getBoundingClientRect().height}px`;
        ["[data-statistics-description]", "[data-statistics-summary]", "[data-statistics-results]"].forEach((selector) => {
          statisticsPage.querySelector(selector).innerHTML = pageNext.querySelector(selector).innerHTML;
        });
        statisticsPage.querySelector(".statistics-chart").setAttribute("aria-label", pageNext.querySelector(".statistics-chart").getAttribute("aria-label"));
        if (!fromHistory) history.pushState({ statistics: true }, "", url.href);
        committedUrl = new URL(url.href);
        window.scrollTo({ left: position.x, top: position.y, behavior: "instant" });
        status.textContent = "";
      } catch (error) {
        if (version !== requestVersion || error.name === "AbortError") return;
        selectedUrl = new URL(committedUrl.href);
        applySelection(committedUrl, true);
        status.textContent = "Не удалось обновить статистику. Попробуйте выбрать период или график ещё раз.";
      } finally {
        if (version === requestVersion) statisticsPage.removeAttribute("aria-busy");
      }
    };

    applySelection(selectedUrl, true);
    requestAnimationFrame(() => highlight.classList.remove("is-instant"));
    new ResizeObserver(() => applySelection(selectedUrl, true)).observe(periods);
    periods.addEventListener("click", (event) => {
      const link = event.target.closest("a");
      if (!link || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
      event.preventDefault();
      const url = new URL(link.href);
      if (url.href === selectedUrl.href && !statisticsPage.hasAttribute("aria-busy")) return;
      updateStatistics(url, event.detail === 0);
    });
    metricForm.addEventListener("submit", (event) => {
      event.preventDefault();
      const url = new URL(selectedUrl.href);
      const metric = event.submitter?.value || metricForm.querySelector("[data-sort-native]").value;
      url.searchParams.set("metric", metric);
      if (typeof metricMenu.hidePopover === "function" && metricMenu.matches(":popover-open")) metricMenu.hidePopover();
      metricTrigger.focus({ preventScroll: true });
      updateStatistics(url);
    });
    window.addEventListener("popstate", () => {
      if (location.pathname === committedUrl.pathname) updateStatistics(new URL(location.href), true, true);
    });
  }

  document.querySelectorAll("[data-gallery]").forEach((gallery) => {
    const images = [...gallery.querySelectorAll("[data-gallery-image]")];
    const buttons = [...gallery.querySelectorAll("[data-gallery-button]")];
    const main = gallery.querySelector(".gallery-main");
    const counter = gallery.querySelector("[data-gallery-counter]");
    let requestedIndex = 0;

    buttons.forEach((button) => {
      button.addEventListener("click", async (event) => {
        const index = Number(button.dataset.galleryButton);
        requestedIndex = index;
        const image = images[index];
        if (typeof image.decode === "function") {
          try {
            await image.decode();
          } catch {
            // Keep the last visible photo while store-images.js retries the failed one.
            if (image.naturalWidth === 0) return;
          }
        }
        if (requestedIndex !== index) return;

        main.classList.toggle("keyboard-change", event.detail === 0);
        images.forEach((item, position) => {
          item.classList.toggle("is-active", position === index);
          item.setAttribute("aria-hidden", String(position !== index));
        });
        buttons.forEach((item, position) => {
          item.classList.toggle("is-active", position === index);
          item.setAttribute("aria-pressed", String(position === index));
        });
        if (counter) counter.textContent = `${index + 1} / ${images.length}`;
      });
    });
  });

  const saveCatalogScroll = () => {
    try {
      sessionStorage.setItem(window.storeStorageKey("pending-catalog-scroll", "session"), String(window.scrollY));
    } catch {
      // Navigation remains available when browser storage is disabled.
    }
  };

  document.querySelectorAll(".catalog-section form[data-preserve-catalog-scroll]").forEach((form) => {
    form.addEventListener("submit", saveCatalogScroll);
  });

  document.querySelectorAll(".catalog-section a[data-preserve-catalog-scroll]").forEach((link) => {
    link.addEventListener("click", (event) => {
      if (event.button === 0 && !event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey) {
        saveCatalogScroll();
      }
    });
  });

  const collectionLink = document.querySelector("[data-scroll-to-catalog]");
  collectionLink?.addEventListener("click", (event) => {
    const target = document.querySelector(collectionLink.getAttribute("href"));
    if (!target || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;

    event.preventDefault();
    history.pushState(null, "", collectionLink.getAttribute("href"));
    target.scrollIntoView({
      behavior: window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth",
      block: "start"
    });
  });

  // Store only local catalog position; query parameters travel in the product URL.
  document.querySelectorAll("[data-catalog-product], .hero-visual").forEach((link) => {
    link.addEventListener("click", () => {
      try {
        sessionStorage.setItem(window.storeStorageKey("catalog-position", "session"), JSON.stringify({
          url: location.pathname + location.search,
          y: window.scrollY
        }));
      } catch {
        // Navigation remains available when browser storage is disabled.
      }
    });
  });

  document.querySelectorAll("[data-catalog-back]").forEach((link) => {
    link.addEventListener("click", () => {
      try {
        sessionStorage.setItem(window.storeStorageKey("restore-catalog", "session"), "true");
      } catch {
        // The return link still preserves the filters without storage.
      }
    });
  });

  if (document.querySelector(".catalog-section")) {
    try {
      const pendingScroll = sessionStorage.getItem(window.storeStorageKey("pending-catalog-scroll", "session"));
      sessionStorage.removeItem(window.storeStorageKey("pending-catalog-scroll", "session"));
      const navigation = performance.getEntriesByType("navigation")[0];
      const shouldRestore = sessionStorage.getItem(window.storeStorageKey("restore-catalog", "session")) === "true" ||
        navigation?.type === "back_forward";
      sessionStorage.removeItem(window.storeStorageKey("restore-catalog", "session"));
      const saved = JSON.parse(sessionStorage.getItem(window.storeStorageKey("catalog-position", "session")) || "null");
      const restoreY = pendingScroll === null ?
        (shouldRestore && saved?.url === location.pathname + location.search ? saved.y : null) :
        Number(pendingScroll);
      if (restoreY !== null) {
        requestAnimationFrame(() => window.scrollTo({ top: restoreY, behavior: "instant" }));
      }
    } catch {
      // An expired or unavailable position never prevents rendering.
    }
  }

  document.querySelectorAll("form[data-confirm]").forEach((form) => {
    form.addEventListener("submit", (event) => {
      if (!window.confirm(form.dataset.confirm)) event.preventDefault();
    });
  });

})();
