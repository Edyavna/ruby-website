// Render fixtures first using render_variant_preview.rb against the test database.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright');
const fixtures = process.env.VARIANT_PREVIEW_DIR || 'tmp/variant-preview';
(async () => {
  const browser = await chromium.launch({headless:true, channel:'chrome'});
  try {
    for (const store of ['main','second']) {
      const page = await browser.newPage({viewport:{width:390,height:844}});
      const errors=[];
      page.on('pageerror', error=>errors.push(error.message));
      const products=JSON.parse(fs.readFileSync(path.join(fixtures,`${store}-items.json`),'utf8'));
      await page.route('**/*', route=> {
        const url=new URL(route.request().url());
        if(url.pathname==='/favorites/sync')return route.fulfill({status:204});
        if(url.pathname==='/cart/items')return route.fulfill({json:products});
        if(url.pathname==='/cart'||url.pathname.startsWith('/products/')) {
          const type=url.pathname==='/cart'?'cart':'product';
          return route.fulfill({contentType:'text/html',body:fs.readFileSync(path.join(fixtures,`${store}-${type}.html`),'utf8')});
        }
        const asset=path.join('public',url.pathname);
        if(fs.existsSync(asset)&&fs.statSync(asset).isFile())return route.fulfill({path:asset});
        return route.fulfill({status:404,body:''});
      });
      await page.goto(`https://variants.test${products[0].url}`);
      const form=page.locator('[data-cart-add]');
      assert.equal(await form.locator('input[value="L"]').isDisabled(),true);
      await form.locator('[data-cart-add-button]').click();
      assert.equal(await form.locator('[data-product-count]').textContent(),'1');
      assert.equal(await form.locator('[data-product-plus]').isDisabled(),true);
      await form.locator('label[for="cart-size-1"]').click();
      assert.equal(await form.locator('[data-cart-add-button]').isVisible(),true);
      await form.locator('[data-cart-add-button]').click();
      await form.locator('[data-product-plus]').click();
      assert.equal(await form.locator('[data-product-count]').textContent(),'2');
      assert.match(await form.locator('[data-product-cart-state]').textContent(),/S × 1.*M × 2.*Всего: 3/);
      await form.locator('label[for="cart-size-0"]').click();
      assert.equal(await form.locator('[data-product-count]').textContent(),'1');
      await form.locator('[data-product-minus]').click();
      assert.match(await form.locator('[data-product-cart-state]').textContent(),/M × 2/);
      assert.doesNotMatch(await form.locator('[data-product-cart-state]').textContent(),/S ×/);
      await form.locator('[data-cart-add-button]').click();
      await page.locator('.purchase-panel').scrollIntoViewIfNeeded();
      await page.screenshot({path:path.join(fixtures,`${store}.png`)});
      await page.goto('https://variants.test/cart');
      await page.waitForFunction(()=>document.querySelector('[data-cart-page]').getAttribute('aria-busy')!=='true');
      const rows=page.locator('[data-cart-row]');
      assert.equal(await rows.count(),2);
      // S is at its limit while M can independently grow from 2 to 3.
      const mRow=rows.filter({hasText:'M'});
      const sRow=rows.filter({hasText:'S'});
      assert.equal(await sRow.locator('[data-cart-action="plus"]').isDisabled(),true);
      await mRow.locator('[data-cart-action="plus"]').click();
      assert.equal(await mRow.locator('.cart-quantity span').textContent(),'3');
      assert.equal(await mRow.locator('[data-cart-action="plus"]').isDisabled(),true);
      await sRow.locator('[data-cart-action="remove"]').click();
      assert.equal(await rows.count(),1);
      assert.equal(await mRow.locator('.cart-quantity span').textContent(),'3');
      products[0].size_stock.M = 1;
      products[0].quantity = 2;
      await page.goto('https://variants.test' + products[0].url);
      await page.waitForFunction(() => document.querySelector('[data-cart-add]').dataset.stock === '2');
      assert.equal(await form.locator('[data-product-count]').textContent(), '3');
      assert.equal(await form.locator('[data-product-plus]').isDisabled(), true);
      assert.match(await form.locator('[data-product-stock-state]').textContent(), /Уменьшите/);
      await form.locator('[data-product-remove]').click();
      assert.equal(await form.locator('[data-cart-add-button]').isVisible(), true);
      assert.deepEqual(errors,[]);
      console.log(`${store}: switching sizes, summary, individual limits, minus/remove isolation and cart verified`);
      await page.close();
    }
  } finally {await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
