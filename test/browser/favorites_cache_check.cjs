const assert = require("node:assert/strict");
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || "playwright");

(async () => {
  const base = process.env.PHOTO_TEST_URL || "http://localhost:3000";
  const browser = await chromium.launch({ headless: true, channel: "chrome" });
  try {
    const context = await browser.newContext({ viewport: { width: 390, height: 844 },
      extraHTTPHeaders: { "Sec-Purpose": "prefetch" } });
    if (process.env.PHOTO_TEST_CONSENT) {
      const [name, value] = process.env.PHOTO_TEST_CONSENT.split("=");
      await context.addCookies([{ name, value, url: base }]);
    }
    await context.addInitScript(() => {
      const originalFetch = window.fetch.bind(window);
      window.fetch = (input, options) => typeof input === "string" && input === "/favorites/sync" ?
        Promise.resolve(new Response(null, { status: 204 })) : originalFetch(input, options);
    });
    const page = await context.newPage();
    const errors = [];
    page.on("pageerror", (error) => errors.push(error.message));
    const settled = () => page.waitForFunction(() => !document.querySelector("[data-favorites-content]").hasAttribute("aria-busy"));
    const hold = async () => {
      let release;
      const gate = new Promise((resolve) => { release = resolve; });
      await page.route("**/favorites?**", async (route) => { await gate; await route.continue(); });
      return release;
    };
    const unhold = () => page.unroute("**/favorites?**");
    await page.goto(base, { waitUntil: "networkidle" });
    const id = await page.locator("[data-favorite-card]").first().getAttribute("data-favorite-card");
    await page.locator(`[data-favorite-card="${id}"] [data-favorite-id]`).click();
    let release = await hold();
    await page.goto(`${base}/favorites`, { waitUntil: "domcontentloaded" });
    await page.waitForSelector("[data-favorite-card]");
    assert.equal(await page.locator("[data-favorites-content] .favorites-empty").count(), 0);
    assert.equal(await page.locator("[data-favorites-message]").textContent(), "");
    release();
    await settled();
    await unhold();

    // A response for the old selection must not resurrect a removed favorite.
    release = await hold();
    await page.reload({ waitUntil: "domcontentloaded" });
    await page.waitForFunction(() => document.querySelector("[data-favorites-content]").hasAttribute("aria-busy"));
    await page.locator(`[data-favorite-id="${id}"]`).click();
    assert.equal(await page.locator("[data-favorite-card]").count(), 0);
    const oldResponse = page.waitForResponse((response) => response.url().includes("/favorites?"));
    release();
    await (await oldResponse).finished();
    await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    assert.equal(await page.locator("[data-favorite-card]").count(), 0);
    assert.equal(await page.locator("[data-favorites-content] .favorites-empty").count(), 1);
    await unhold();

    // Cold nonempty favorites must not show the empty-list message.
    await page.evaluate((id) => {
      localStorage.setItem(window.storeStorageKey("store-favorites:v1"), JSON.stringify([id]));
      sessionStorage.removeItem(window.storeStorageKey("store-favorites-preview:v1", "session"));
    }, id);
    release = await hold();
    await page.reload({ waitUntil: "domcontentloaded" });
    await page.waitForFunction(() => document.querySelector("[data-favorites-content]").hasAttribute("aria-busy"));
    assert.equal(await page.locator("[data-favorites-content] .favorites-empty").count(), 0);
    assert.equal(await page.locator("[data-favorite-card]").count(), 0);
    release();
    await settled();
    await unhold();
    assert.equal(await page.locator("[data-favorite-card]").count(), 1);

    await page.route("**/favorites?**", (route) => route.abort());
    await page.reload({ waitUntil: "domcontentloaded" });
    await page.waitForFunction(() => document.querySelector("[data-favorites-message]").textContent.includes("Не удалось"));
    assert.equal(await page.locator("[data-favorite-card]").count(), 1, "network failure should preserve the preview");
    await unhold();

    await page.evaluate(() => {
      const key = window.storeStorageKey("store-favorites-preview:v1", "session");
      const saved = JSON.parse(sessionStorage.getItem(key));
      saved[0].html = saved[0].html.replace("<article ", '<article onclick="window.badPreview=true" ') +
        '<script>window.badPreview=true</script><img src="https://invalid.example/test" onerror="window.badPreview=true">';
      sessionStorage.setItem(key, JSON.stringify(saved));
    });
    release = await hold();
    await page.reload({ waitUntil: "domcontentloaded" });
    await page.waitForSelector("[data-favorite-card]");
    assert.equal(await page.locator("[data-favorites-content] script, [data-favorites-content] [onclick], [data-favorites-content] [onerror]").count(), 0);
    assert.equal(await page.evaluate(() => Boolean(window.badPreview)), false);
    release();
    await settled();
    await unhold();

    await page.evaluate(() => sessionStorage.setItem(window.storeStorageKey("store-favorites-preview:v1", "session"), "{"));
    await page.reload({ waitUntil: "networkidle" });
    assert.equal(await page.locator("[data-favorite-card]").count(), 1);
    await page.addInitScript(() => Object.defineProperty(window, "sessionStorage", { get() { throw new Error("Storage disabled"); } }));
    await page.reload({ waitUntil: "networkidle" });
    assert.equal(await page.locator("[data-favorite-card]").count(), 1);
    assert.deepEqual(errors, []);
    console.log(JSON.stringify({ base, catalogPreview: true, staleResponseIgnored: true,
      noFalseEmptyState: true, offlinePreview: true, sanitizedPreview: true,
      malformedStorageFallback: true, blockedStorageFallback: true, jsErrors: errors.length }, null, 2));
  } finally { await browser.close(); }
})().catch((error) => { console.error(error); process.exitCode = 1; });
