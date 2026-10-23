// Optional browser regression: PLAYWRIGHT_MODULE can point to an installed Playwright package.
// Run against a prepared storefront containing at least one published product with photos.
const assert = require("node:assert/strict");
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || "playwright");

(async () => {
  const base = process.env.PHOTO_TEST_URL || "http://localhost:3000";
  const browser = await chromium.launch({ headless: true, channel: "chrome" });
  try {
    const context = await browser.newContext({
      viewport: { width: 390, height: 844 }, deviceScaleFactor: 2,
      extraHTTPHeaders: { "Sec-Purpose": "prefetch" }
    });
    if (process.env.PHOTO_TEST_CONSENT) {
      const [name, value] = process.env.PHOTO_TEST_CONSENT.split("=");
      await context.addCookies([{ name, value, url: base }]);
    }
    // Avoid writing test likes to the live store's statistics.
    // Playwright network routing disables HTTP caching, so suppress only this
    // optional analytics fetch in-page rather than intercepting network traffic.
    await context.addInitScript(() => {
      const originalFetch = window.fetch.bind(window);
      window.fetch = (input, options) => {
        if (typeof input === "string" && new URL(input, location.href).pathname === "/favorites/sync") {
          return Promise.resolve(new Response(null, { status: 204 }));
        }
        return originalFetch(input, options);
      };
    });
    const page = await context.newPage();
    const errors = [];
    page.on("pageerror", (error) => errors.push(error.message));
    const session = await context.newCDPSession(page);
    await session.send("Network.enable");
    const cached = new Set();
    const photos = [];
    session.on("Network.requestServedFromCache", ({ requestId }) => cached.add(requestId));
    session.on("Network.responseReceived", ({ requestId, type, response }) => {
      if (type === "Image") photos.push({ requestId, url: response.url, status: response.status, disk: response.fromDiskCache });
    });
    const waitPhotos = async () => {
      await page.waitForFunction(() => [...document.images].every((image) =>
        image.loading === "lazy" || (image.complete && image.naturalWidth > 0)), null, { timeout: 15000 });
    };
    await page.goto(base, { waitUntil: "networkidle" });
    await waitPhotos();
    const href = await page.locator("a[data-catalog-product]").first().getAttribute("href");
    assert.ok(href, "a published product is required");
    await page.goto(new URL(href, base).href, { waitUntil: "networkidle" });
    await waitPhotos();
    const imageCount = await page.locator("[data-gallery-image]").count();
    assert.ok(imageCount > 0);
    if (imageCount > 1) {
      await page.locator('[data-gallery-button="1"]').click();
      await page.waitForFunction(() => document.querySelector('[data-gallery-image="1"]').classList.contains("is-active"));
    }
    const productId = await page.locator("[data-cart-add]").getAttribute("data-product-id");
    await page.evaluate((id) => {
      const size = document.querySelector('input[name="size"]:checked')?.value || "";
      localStorage.setItem(window.storeStorageKey("store-cart:v1"), JSON.stringify([{ id, size, quantity: 1 }]));
      localStorage.setItem(window.storeStorageKey("store-favorites:v1"), JSON.stringify([id]));
    }, productId);
    await page.goto(`${base}/cart`, { waitUntil: "networkidle" });
    await waitPhotos();
    const cartImage = await page.locator(".cart-item-image img").elementHandle();
    assert.ok(cartImage);
    await page.evaluate(() => window.dispatchEvent(new StorageEvent("storage", { key: window.storeStorageKey("store-cart:v1") })));
    await page.waitForFunction(() => !document.querySelector("[data-cart-page]").hasAttribute("aria-busy"));
    assert.ok(await cartImage.evaluate((image) => image.isConnected && document.querySelector(".cart-item-image img") === image),
      "background validation must keep the same image element");

    let release;
    const gate = new Promise((resolve) => { release = resolve; });
    await page.route("**/cart/items?**", async (route) => { await gate; await route.continue(); });
    await page.reload({ waitUntil: "domcontentloaded" });
    await page.waitForFunction(() => {
      const image = document.querySelector(".cart-item-image img");
      return image?.complete && image.naturalWidth > 0;
    }, null, { timeout: 5000 });
    assert.equal(await page.locator("[data-cart-status]").textContent(), "");
    assert.equal(await page.locator("[data-cart-status]").isVisible(), false);
    const beforeValidation = await page.locator("[data-cart-layout]").boundingBox();
    assert.equal(await page.locator("[data-cart-checkout]").isDisabled(), true);
    release();
    await page.waitForFunction(() => !document.querySelector("[data-cart-page]").hasAttribute("aria-busy"));
    const afterValidation = await page.locator("[data-cart-layout]").boundingBox();
    assert.equal(afterValidation.y, beforeValidation.y, "background validation must not move the cart");
    await page.unroute("**/cart/items?**");

    await page.goto(`${base}/favorites`, { waitUntil: "networkidle" });
    await waitPhotos();
    assert.equal(await page.locator("[data-favorite-card]").count(), 1);
    let releaseFavorites;
    const favoritesGate = new Promise((resolve) => { releaseFavorites = resolve; });
    await page.route("**/favorites?**", async (route) => { await favoritesGate; await route.continue(); });
    await page.reload({ waitUntil: "domcontentloaded" });
    await page.waitForFunction(() => {
      const image = document.querySelector("[data-favorite-card] img");
      return image?.complete && image.naturalWidth > 0;
    });
    assert.equal(await page.locator("[data-favorites-content] .favorites-empty").count(), 0);
    assert.equal(await page.locator("[data-favorites-message]").textContent(), "");
    const favoriteImage = await page.locator("[data-favorite-card] img").elementHandle();
    const beforeFavorites = await page.locator("[data-favorite-card]").boundingBox();
    releaseFavorites();
    await page.waitForFunction(() => !document.querySelector("[data-favorites-content]").hasAttribute("aria-busy"));
    assert.ok(await favoriteImage.evaluate((image) => image.isConnected && document.querySelector("[data-favorite-card] img") === image));
    const afterFavorites = await page.locator("[data-favorite-card]").boundingBox();
    assert.equal(afterFavorites.y, beforeFavorites.y);
    await page.unroute("**/favorites?**");
    await page.goto(new URL(href, base).href, { waitUntil: "networkidle" });
    await waitPhotos();
    const broken = await page.locator("img").evaluateAll((images) => images.filter((image) => image.complete && image.naturalWidth === 0).length);
    assert.equal(broken, 0);
    assert.deepEqual(errors, []);
    const cacheHits = photos.filter((photo) => photo.disk || cached.has(photo.requestId));
    assert.ok(cacheHits.length > 0, "repeat photos should come from the browser cache");
    assert.ok(photos.every((photo) => !photo.url.includes("/disk/") && !photo.url.includes("/blobs/redirect/")));
    console.log(JSON.stringify({ base, imageCount, broken, jsErrors: errors.length, imageResponses: photos.length,
      cacheHits: cacheHits.length, cartImagePreserved: true, previewBeforeNetworkResponse: true,
      favoritesPreviewBeforeNetworkResponse: true, favoritesImagePreserved: true, noLoadingLayoutShift: true }, null, 2));
  } finally {
    await browser.close();
  }
})().catch((error) => { console.error(error); process.exitCode = 1; });
