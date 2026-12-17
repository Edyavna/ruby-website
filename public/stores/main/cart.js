(() => {
  "use strict";
  const basePath = document.body.dataset.storeBasePath || "";

  const tabBar = document.querySelector(".tab-bar");
  if (tabBar) {
    const tabs = [...tabBar.querySelectorAll(".tab-bar-item")];
    const activeIndex = tabs.findIndex((tab) => tab.classList.contains("is-active"));
    const motionKey = window.storeStorageKey("store-tab-navigation:v1", "session");
    const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
    if (activeIndex >= 0) {
      const indicator = document.createElement("span");
      indicator.className = "tab-bar-indicator";
      indicator.setAttribute("aria-hidden", "true");
      indicator.style.transform = `translateX(${activeIndex * 100}%)`;
      tabBar.prepend(indicator);
      tabBar.classList.add("has-indicator");
      let movement;
      try {
        const previous = JSON.parse(sessionStorage.getItem(motionKey) || "null");
        sessionStorage.removeItem(motionKey);
        if (previous && previous.target === location.pathname &&
            Date.now() - previous.at < 15000 && Number.isFinite(previous.from) &&
            previous.from >= 0 && previous.from <= tabs.length - 1 &&
            previous.from !== activeIndex && !reducedMotion.matches && indicator.animate) {
          movement = indicator.animate([
            { transform: `translateX(${previous.from * 100}%)` },
            { transform: `translateX(${activeIndex * 100}%)` }
          ], {
            duration: 220,
            easing: getComputedStyle(document.documentElement).getPropertyValue("--ease-out").trim()
          });
        }
      } catch { /* Navigation works when session storage is unavailable. */ }
      tabs.forEach((tab) => {
        tab.addEventListener("click", (event) => {
          if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
          try {
            sessionStorage.removeItem(motionKey);
            if (event.detail === 0 || reducedMotion.matches) return;
            const transform = getComputedStyle(indicator).transform;
            const offset = transform === "none" ? 0 : new DOMMatrixReadOnly(transform).m41;
            const from = Math.max(0, Math.min(tabs.length - 1, offset / indicator.offsetWidth));
            sessionStorage.setItem(motionKey, JSON.stringify({
              from, target: new URL(tab.href).pathname, at: Date.now()
            }));
          } catch { /* Keep normal link behavior without animation persistence. */ }
        });
      });
      window.addEventListener("pageshow", (event) => {
        if (event.persisted) {
          movement?.cancel();
          try { sessionStorage.removeItem(motionKey); } catch { /* Optional storage. */ }
        }
      });
      reducedMotion.addEventListener("change", () => {
        if (reducedMotion.matches) movement?.cancel();
      });
    }
  }

  const storageKey = window.storeStorageKey("store-cart:v1", "local");
  const page = document.querySelector("[data-cart-page]");
  const money = (value) => new Intl.NumberFormat("ru-RU", {
    style: "currency", currency: "RUB", maximumFractionDigits: 2
  }).format(value);
  const read = () => {
    try {
      const value = JSON.parse(localStorage.getItem(storageKey) || "[]");
      if (!Array.isArray(value)) return [];
      const seen = new Set();
      return value.filter((row) => {
        if (!row || !/^\d+$/.test(row.id) || typeof row.size !== "string" ||
            !Number.isInteger(row.quantity) || row.quantity < 1 || row.quantity > 99) return false;
        const key = JSON.stringify([row.id, row.size]);
        if (seen.has(key)) return false;
        seen.add(key);
        return true;
      }).slice(0, 100);
    } catch { return []; }
  };
  let cart = read();
  const previewKey = window.storeStorageKey("store-cart-preview:v1", "session");
  const previewLifetime = 30 * 60 * 1000;
  const validPreview = (entry) => entry && /^\d+$/.test(entry.id) &&
    typeof entry.name === "string" && typeof entry.price === "string" &&
    Number.isFinite(Number(entry.price)) && Number.isInteger(entry.quantity) &&
    Array.isArray(entry.sizes) && entry.sizes.every((size) => typeof size === "string") &&
    entry.url === `${basePath}/products/${entry.id}` &&
    (entry.image === null || (typeof entry.image === "string" && entry.image.startsWith("/rails/active_storage/blobs/proxy/")));
  const readPreview = () => {
    try {
      const saved = JSON.parse(sessionStorage.getItem(previewKey) || "null");
      if (!saved || !Array.isArray(saved.products) || !Number.isFinite(saved.at) ||
          Date.now() - saved.at > previewLifetime || saved.at > Date.now()) return [];
      return saved.products.filter(validPreview).slice(-100);
    } catch { return []; }
  };
  const rememberProducts = (fresh, requestedIds) => {
    try {
      const merged = readPreview().filter((product) => !requestedIds.includes(product.id));
      sessionStorage.setItem(previewKey, JSON.stringify({
        at: Date.now(), products: [...merged, ...fresh.filter(validPreview)].slice(-100)
      }));
    } catch { /* Preview caching is optional; the cart itself remains in localStorage. */ }
  };
  let products = readPreview();
  let loading = false;
  let checkingOut = false;
  let requestNumber = 0;
  const productForms = [...document.querySelectorAll("[data-cart-add]")];
  const totalFor = (id, rows = cart) => rows.filter((row) => row.id === id).reduce((sum, row) => sum + row.quantity, 0);
  const selectedSize = (form) => form.querySelector('input[name="size"]:checked')?.value || new FormData(form).get("size") || "";
  const formStock = (form) => {
    try { return JSON.parse(form.dataset.sizeStock || "null"); } catch { return null; }
  };
  const rowStock = (product, size) => product?.size_stock ? (product.size_stock[size] || 0) : (product?.quantity || 0);
  const rowTotal = (product, row, rows = cart) => product?.size_stock ?
    rows.filter((item) => item.id === row.id && item.size === row.size).reduce((sum, item) => sum + item.quantity, 0) : totalFor(row.id, rows);
  const updateProductForms = () => {
    productForms.forEach((form) => {
      const id = form.dataset.productId;
      const size = selectedSize(form);
      const stockMap = formStock(form);
      const stock = stockMap ? (stockMap[size] || 0) : Number(form.dataset.stock);
      const selected = cart.find((row) => row.id === id && row.size === size);
      const count = selected?.quantity || 0;
      const total = stockMap ? count : totalFor(id);
      const add = form.querySelector("[data-cart-add-button]");
      const controls = form.querySelector("[data-product-quantity]");
      const message = form.querySelector("[data-product-cart-state]");
      add.hidden = stock === 0 || count > 0 || (stock === 1 && total > 0);
      add.disabled = total >= stock;
      controls.hidden = count === 0;
      form.querySelector("[data-product-count]").textContent = count;
      form.querySelector("[data-product-minus]").disabled = count === 0;
      form.querySelector("[data-product-plus]").disabled = total >= stock || count >= 99;
      const variants = cart.filter((row) => row.id === id);
      const summary = variants.map((row) => `${row.size || "Без размера"} × ${row.quantity}`).join(" · ");
      const allCount = totalFor(id);
      message.textContent = allCount ? `В корзине: ${summary}. Всего: ${allCount} шт.` : "";
      const stockState = form.querySelector("[data-product-stock-state]");
      if (stockState) stockState.textContent = total > stock ?
        `В наличии ${stock} шт. Уменьшите количество выбранного размера.` :
        (stock === 0 ? "Выбранный размер закончился." : `В наличии: ${stock} шт.`);
      if (stockMap) form.querySelectorAll('input[name="size"]').forEach((input) => {
        input.disabled = !(stockMap[input.value] > 0);
      });
    });
  };
  const status = (message) => {
    const element = page?.querySelector("[data-cart-status]");
    if (element) element.textContent = message;
  };
  const badge = () => {
    const count = cart.reduce((sum, row) => sum + row.quantity, 0);
    document.querySelectorAll("[data-cart-count]").forEach((element) => {
      element.hidden = count === 0;
      element.textContent = count > 99 ? "99+" : count;
      element.setAttribute("aria-label", `Товаров в корзине: ${count}`);
    });
  };
  const save = (next) => {
    try {
      localStorage.setItem(storageKey, JSON.stringify(next));
      cart = next;
      badge();
      updateProductForms();
      return true;
    } catch {
      const message = "Не удалось сохранить корзину. Разрешите хранение данных сайта в браузере.";
      if (page) status(message);
      else document.querySelector("[data-cart-add-status]").textContent = message;
      return false;
    }
  };
  const node = (tag, className, text) => {
    const element = document.createElement(tag);
    if (className) element.className = className;
    if (text !== undefined) element.textContent = text;
    return element;
  };
  const render = () => {
    badge();
    if (!page) return;
    const container = page.querySelector("[data-cart-items]");
    const focused = document.activeElement;
    const focusIndex = focused?.closest("[data-cart-row]")?.dataset.cartRow;
    const focusAction = focused?.dataset.cartAction;
    const existingRows = new Map([...container.children].map((row) => [row.dataset.cartKey, row]));
    const retained = new Set();
    let total = 0;
    let valid = cart.length > 0;
    cart.forEach((row, index) => {
      const product = products.find((item) => item.id === row.id);
      const available = product && rowStock(product, row.size) > 0 && (product.sizes.length ? product.sizes.includes(row.size) : row.size === "");
      const exceedsStock = product && rowTotal(product, row) > rowStock(product, row.size);
      if (!available) valid = false;
      if (exceedsStock) valid = false;
      const key = JSON.stringify([row.id, row.size]);
      const article = existingRows.get(key) || node("article", "product-card cart-item");
      retained.add(article);
      article.dataset.cartKey = key;
      article.dataset.cartRow = index;
      let imageLink = article.querySelector(".cart-item-image");
      if (!imageLink || imageLink.tagName.toLowerCase() !== (product ? "a" : "div")) {
        const replacement = node(product ? "a" : "div", "product-image cart-item-image");
        if (imageLink) imageLink.replaceWith(replacement);
        else article.prepend(replacement);
        imageLink = replacement;
      }
      if (product) imageLink.href = product.url;
      if (product?.image) {
        let image = imageLink.querySelector("img");
        if (!image) {
          image = node("img");
          imageLink.replaceChildren(image);
        }
        if (image.getAttribute("src") !== product.image) image.src = product.image;
        image.alt = product.name;
        image.loading = index < 4 ? "eager" : "lazy";
      } else {
        imageLink.textContent = product?.name.charAt(0) || "—";
        if (product) imageLink.setAttribute("aria-label", product.name);
      }
      const copy = node("div", "product-card-copy cart-item-copy");
      const title = node("h3");
      const link = node(product ? "a" : "span", "product-card-link", product?.name || `Товар №${row.id}`);
      if (product) link.href = product.url;
      title.append(link);
      copy.append(title, node("p", "product-meta", [row.size || "Размер уточняется", product?.brand].filter(Boolean).join(" · ")));
      if (!available && !loading) copy.append(node("p", "contact-unavailable", "Товар или выбранный размер больше недоступен. Удалите его из корзины."));
      else if (exceedsStock && !loading) copy.append(node("p", "contact-unavailable", `В наличии ${rowStock(product, row.size)} шт. Уменьшите количество.`));
      if (product) copy.append(node("p", "product-card-price", money(Number(product.price))));
      const controls = node("div", "cart-item-controls");
      const quantity = node("div", "cart-quantity");
      const action = (label, type, text) => {
        const button = node("button", type === "remove" ? "text-link" : "", text);
        button.type = "button";
        button.dataset.cartAction = type;
        button.setAttribute("aria-label", `${label}: ${product?.name || row.id}${row.size ? `, ${row.size}` : ""}`);
        button.disabled = checkingOut;
        return button;
      };
      const minus = action("Уменьшить количество", "minus", "−");
      minus.disabled = checkingOut;
      const plus = action("Увеличить количество", "plus", "+");
      plus.disabled = checkingOut || row.quantity === 99 || !available || rowTotal(product, row) >= rowStock(product, row.size) || loading;
      quantity.append(minus, node("span", "", row.quantity), plus);
      controls.append(quantity, action("Удалить из корзины", "remove", "Удалить"));
      copy.append(controls);
      const previousCopy = article.querySelector(".cart-item-copy");
      if (previousCopy) previousCopy.replaceWith(copy);
      else article.append(copy);
      if (available) {
        total += Math.round(Number(product.price) * 100) * row.quantity;
      }
      if (container.children[index] !== article) container.insertBefore(article, container.children[index] || null);
    });
    [...container.children].forEach((article) => {
      if (!retained.has(article)) article.remove();
    });
    page.querySelector("[data-cart-layout]").hidden = cart.length === 0;
    page.querySelector("[data-cart-empty]").hidden = cart.length > 0;
    page.querySelector("[data-cart-total]").textContent = money(total / 100);
    page.querySelector("[data-cart-summary]").textContent = cart.length ? `Вещей: ${cart.reduce((sum, row) => sum + row.quantity, 0)}` : "";
    const checkout = page.querySelector("[data-cart-checkout]");
    checkout.disabled = !valid || loading || checkingOut || page.dataset.contactAvailable !== "true";
    checkout.textContent = checkingOut ? "Проверяем заказ…" : "Заказать в Telegram";
    if (focusIndex !== undefined && focusAction) {
      const target = container.querySelector(`[data-cart-row="${focusIndex}"] [data-cart-action="${focusAction}"]:not(:disabled)`)
        || container.querySelector("[data-cart-action=remove]") || page.querySelector("[data-cart-empty] a");
      target?.focus({ preventScroll: true });
    }
  };
  const load = async () => {
    if (!page) return;
    const request = ++requestNumber;
    loading = true;
    page.setAttribute("aria-busy", "true");
    render();
    status("");
    const query = new URLSearchParams();
    cart.forEach((row) => query.append("ids[]", row.id));
    const requestedIds = [...new Set(cart.map((row) => row.id))];
    try {
      const response = await fetch(`${basePath}/cart/items?${query}`, { cache: "no-store" });
      if (!response.ok) throw new Error();
      const data = await response.json();
      if (request !== requestNumber) return;
      products = data;
      rememberProducts(data, requestedIds);
      loading = false;
      page.removeAttribute("aria-busy");
      render();
      status("");
    } catch {
      if (request !== requestNumber) return;
      page.removeAttribute("aria-busy");
      status("Не удалось проверить корзину. Обновите страницу, чтобы повторить попытку.");
      // Keep checkout disabled until current prices and availability are loaded.
    }
  };

  productForms.forEach((form) => {
    const savedVariant = cart.find((row) => row.id === form.dataset.productId);
    if (savedVariant) {
      const input = [...form.querySelectorAll('input[name="size"]')].find((input) => input.value === savedVariant.size);
      if (input) input.checked = true;
    }
    const picker = form.querySelector("[data-size-picker]");
    if (picker) {
      const track = picker.querySelector("[data-size-track]");
      const choices = [...track.querySelectorAll(".size-picker-option")];
      const activeCopy = node("div", "size-picker-active");
      activeCopy.setAttribute("aria-hidden", "true");
      activeCopy.hidden = true;
      choices.forEach((label) => activeCopy.append(node("span", "size-picker-option", label.textContent)));
      track.append(activeCopy);
      picker.classList.add("is-enhanced");
      const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
      let pointerSelection = false;
      const updateSize = (animate = false) => {
        const input = picker.querySelector("input:checked");
        if (!input || input.disabled) { activeCopy.hidden = true; return; }
        const label = input.nextElementSibling;
        const left = label.parentElement.offsetLeft;
        const right = Math.max(0, track.offsetWidth - left - label.offsetWidth);
        activeCopy.style.transition = animate && !reducedMotion.matches ? "" : "none";
        activeCopy.hidden = false;
        activeCopy.style.clipPath = `inset(0 ${right}px 0 ${left}px round 999px)`;
      };
      picker.addEventListener("pointerdown", () => { pointerSelection = true; });
      picker.addEventListener("keydown", () => { pointerSelection = false; });
      picker.addEventListener("change", () => {
        updateSize(pointerSelection);
        pointerSelection = false;
        form.querySelector("[data-cart-add-status]").textContent = "";
        updateProductForms();
      });
      new ResizeObserver(() => updateSize()).observe(track);
      window.addEventListener("pageshow", () => updateSize());
      updateSize();
    }
    const changeQuantity = (delta) => {
      cart = read();
      const id = form.dataset.productId;
      const size = selectedSize(form);
      const next = cart.map((row) => ({ ...row }));
      const existing = next.find((row) => row.id === id && row.size === size);
      const feedback = form.querySelector("[data-cart-add-status]");
      const stockMap = formStock(form);
      const stock = stockMap ? (stockMap[size] || 0) : Number(form.dataset.stock);
      if (delta > 0 && (stockMap ? (existing?.quantity || 0) : totalFor(id)) >= stock) {
        updateProductForms();
        feedback.textContent = `В наличии ${stock} шт. Больше добавить нельзя.`;
        return;
      }
      if (delta > 0 && (existing?.quantity === 99 || (!existing && next.length >= 100))) {
        feedback.textContent = "Достигнут лимит корзины. Оформите текущий заказ.";
        return;
      }
      if (existing) existing.quantity += delta;
      else if (delta > 0) next.push({ id, size, quantity: 1 });
      if (save(next.filter((row) => row.quantity > 0))) feedback.textContent = "";
    };
    form.addEventListener("submit", (event) => {
      event.preventDefault();
      changeQuantity(1);
      const target = form.querySelector('[data-product-quantity]:not([hidden]) button:not(:disabled):not([hidden])') || form.querySelector("[data-product-cart-state]");
      if (!target.matches("button")) target.setAttribute("tabindex", "-1");
      target.focus({ preventScroll: true });
    });
    form.querySelector("[data-product-minus]").addEventListener("click", () => {
      changeQuantity(-1);
      if (form.querySelector("[data-product-quantity]").hidden) form.querySelector("[data-cart-add-button]").focus({ preventScroll: true });
    });
    form.querySelector("[data-product-plus]").addEventListener("click", () => changeQuantity(1));
    form.querySelector("[data-product-remove]").addEventListener("click", () => {
      cart = read();
      const size = selectedSize(form);
      if (save(cart.filter((row) => row.id !== form.dataset.productId || row.size !== size))) {
        form.querySelector("[data-cart-add-status]").textContent = "";
        form.querySelector("[data-cart-add-button]").focus({ preventScroll: true });
      }
    });
  });
  page?.addEventListener("click", (event) => {
    const button = event.target.closest("[data-cart-action]");
    if (!button || checkingOut) return;
    const index = Number(button.closest("[data-cart-row]").dataset.cartRow);
    const selected = cart[index];
    cart = read();
    const next = cart.map((row) => ({ ...row }));
    const currentIndex = next.findIndex((row) => row.id === selected.id && row.size === selected.size);
    if (currentIndex < 0) { render(); return; }
    if (button.dataset.cartAction === "remove" || (button.dataset.cartAction === "minus" && next[currentIndex].quantity <= 1)) next.splice(currentIndex, 1);
    else {
      const product = products.find((item) => item.id === selected.id);
      if (button.dataset.cartAction === "plus" && (!product || rowTotal(product, selected, next) >= rowStock(product, selected.size) || next[currentIndex].quantity >= 99)) { render(); return; }
      next[currentIndex].quantity += button.dataset.cartAction === "plus" ? 1 : -1;
    }
    if (save(next)) { status(""); render(); }
  });
  page?.querySelector("[data-cart-checkout]").addEventListener("click", async () => {
    if (checkingOut || loading) return;
    checkingOut = true;
    render();
    status("");
    try {
      const response = await fetch(`${basePath}/cart/checkout`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
        },
        body: JSON.stringify({ items: cart })
      });
      const data = await response.json();
      if (!response.ok) throw new Error(data.error || "Не удалось подготовить заказ. Попробуйте ещё раз.");
      window.location.assign(data.url);
    } catch (error) {
      await load();
      status(error.message || "Не удалось подготовить заказ. Попробуйте ещё раз.");
    } finally {
      checkingOut = false;
      render();
    }
  });
  window.addEventListener("storage", (event) => {
    if (event.key !== storageKey && event.key !== null) return;
    cart = read();
    badge();
    updateProductForms();
    load();
  });
  window.addEventListener("pageshow", () => {
    cart = read();
    badge();
    updateProductForms();
    load();
    productForms.forEach(async (form) => {
      try {
        const query = new URLSearchParams();
        query.append("ids[]", form.dataset.productId);
        const response = await fetch(`${basePath}/cart/items?${query}`, { cache: "no-store" });
        if (!response.ok) return;
        const data = await response.json();
        rememberProducts(data, [form.dataset.productId]);
        const current = data.find((product) => product.id === form.dataset.productId);
        form.dataset.stock = current?.quantity || 0;
        form.dataset.sizeStock = JSON.stringify(current?.size_stock || null);
        updateProductForms();
      } catch { /* The server checks current stock again before checkout. */ }
    });
  });
  badge();
  updateProductForms();
})();
