(() => {
  "use strict";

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

    filterDialog.addEventListener("close", () => {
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
            // Keep the selected image and its alternative text available on load errors.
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
      sessionStorage.setItem("pending-catalog-scroll", String(window.scrollY));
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
        sessionStorage.setItem("catalog-position", JSON.stringify({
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
        sessionStorage.setItem("restore-catalog", "true");
      } catch {
        // The return link still preserves the filters without storage.
      }
    });
  });

  if (document.querySelector(".catalog-section")) {
    try {
      const pendingScroll = sessionStorage.getItem("pending-catalog-scroll");
      sessionStorage.removeItem("pending-catalog-scroll");
      const navigation = performance.getEntriesByType("navigation")[0];
      const shouldRestore = sessionStorage.getItem("restore-catalog") === "true" ||
        navigation?.type === "back_forward";
      sessionStorage.removeItem("restore-catalog");
      const saved = JSON.parse(sessionStorage.getItem("catalog-position") || "null");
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
