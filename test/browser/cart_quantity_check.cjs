const assert = require('node:assert/strict');
const fs = require('node:fs');
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright');
(async () => {
  const browser = await chromium.launch({headless: true, channel: 'chrome'});
  try {
    for (const base of ['public', 'public/stores/main', 'public/stores/second']) {
      const context = await browser.newContext();
      const page = await context.newPage();
      const errors = [];
      page.on('pageerror', error => errors.push(error.message));
      const products = [1, 2].map(id => ({id: String(id), name: `Product ${id}`, price: '100', quantity: id === 1 ? 1 : 3, sizes: [], url: `/products/${id}`, image: null}));
      const form = id => `
        <form class="cart-add-form" data-cart-add data-product-id="${id}" data-stock="${id === 1 ? 1 : 3}">
          <button data-cart-add-button>Add</button>
          <div data-product-quantity><div class="cart-quantity">
            <button type="button" data-product-minus>−</button>
            <output data-product-count></output>
            <button type="button" data-product-plus>+</button>
          </div><button type="button" data-product-remove>Remove</button></div>
          <p data-product-cart-state></p><p data-cart-add-status></p>
        </form>`;
      await page.route('https://quantity.test/**', route => {
        if (route.request().url().includes('/cart/items')) return route.fulfill({json: products});
        return route.fulfill({contentType: 'text/html', body: `
          <style>${fs.readFileSync(`${base}/application.css`, 'utf8')}</style>
          ${form(1)}${form(2)}
          <section class="cart-page" data-cart-page data-contact-available="true">
            <div data-cart-layout><div data-cart-items></div></div>
            <div data-cart-empty><a href="/">Empty</a></div>
            <div data-cart-total></div><div data-cart-summary></div>
            <button data-cart-checkout></button><p data-cart-status></p>
          </section>
          <script>
            window.storeStorageKey = key => key;
            localStorage.setItem('store-cart:v1', JSON.stringify([{id:'1',size:'',quantity:1},{id:'2',size:'',quantity:1}]));
          </script>
          <script>${fs.readFileSync(`${base}/cart.js`, 'utf8')}</script>
        `});
      });
      await page.goto('https://quantity.test/');
      await page.waitForFunction(() => document.querySelector('[data-cart-page]').getAttribute('aria-busy') !== 'true');
      for (const selector of ['[data-cart-add][data-product-id="1"] [data-product-minus]', '[data-cart-add][data-product-id="1"] [data-product-plus]', '[data-cart-row="0"] [data-cart-action="minus"]', '[data-cart-row="0"] [data-cart-action="plus"]']) {
        assert.equal(await page.locator(selector).isVisible(), true, selector);
      }
      const multiple = page.locator('[data-cart-add][data-product-id="2"]');
      assert.equal(await multiple.locator('[data-product-plus]').isVisible(), true);
      await multiple.locator('[data-product-plus]').click();
      assert.equal(await multiple.locator('[data-product-count]').textContent(), '2');
      await multiple.locator('[data-product-minus]').click();
      assert.equal(await multiple.locator('[data-product-count]').textContent(), '1');
      const row = page.locator('[data-cart-row="1"]');
      await row.locator('[data-cart-action="plus"]').click();
      assert.equal(await row.locator('.cart-quantity span').textContent(), '2');
      await row.locator('[data-cart-action="minus"]').click();
      assert.equal(await row.locator('.cart-quantity span').textContent(), '1');
      const colors = await page.locator('[data-cart-add][data-product-id="1"]').evaluate(form => {
        const active = getComputedStyle(form.querySelector('[data-product-plus]'));
        const disabled = getComputedStyle(form.querySelector('[data-product-minus]'));
        return { activeBackground: active.backgroundColor, disabledBackground: disabled.backgroundColor, activeOpacity: active.opacity, disabledOpacity: disabled.opacity };
      });
      assert.equal(colors.activeBackground, 'rgba(0, 0, 0, 0)');
      assert.equal(colors.disabledBackground, 'rgba(0, 0, 0, 0)');
      assert.ok(Number(colors.disabledOpacity) > Number(colors.activeOpacity));
      const singleton = page.locator('[data-cart-add][data-product-id="1"]');
      assert.equal(await singleton.locator('[data-product-minus]').isEnabled(), true);
      assert.equal(await singleton.locator('[data-product-plus]').isDisabled(), true);
      assert.equal(await page.locator('[data-cart-row="0"] [data-cart-action="plus"]').isDisabled(), true);
      for (const selector of [
        '[data-cart-add][data-product-id="1"] [data-product-minus]',
        '[data-cart-add][data-product-id="1"] [data-product-remove]',
        '[data-cart-row="0"] [data-cart-action="minus"]',
        '[data-cart-row="0"] [data-cart-action="remove"]'
      ]) {
        await page.reload();
        await page.waitForFunction(() => document.querySelector('[data-cart-page]').getAttribute('aria-busy') !== 'true');
        await page.locator(selector).click();
        const saved = await page.evaluate(() => JSON.parse(localStorage.getItem('store-cart:v1')));
        assert.equal(saved.some(row => row.id === '1'), false, selector);
      }
      assert.deepEqual(errors, []);
      console.log(`${base}: singleton plus disabled; minus and Remove both delete on both surfaces; multiple quantity +/- works`);
      await context.close();
    }
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });

