const test = require("node:test");
const assert = require("node:assert/strict");
const vm = require("node:vm");
const fs = require("node:fs");

for (const file of ["public/home-navigation.js", "public/stores/main/home-navigation.js", "public/stores/second/home-navigation.js"]) {
  for (const [base, saved, expected] of [
    ["", "/?q=1", "/?q=1"],
    ["/s/second", "/s/second?q=1", "/s/second?q=1"],
    ["/s/second", "/s/second/?q=1", "/s/second/?q=1"],
    ["/s/second", "/?q=1", "/s/second"],
    ["/s/second", "/s/main", "/s/second"]
  ]) {
    test(`${file}: home at ${base || "/"} with saved URL ${saved}`, () => {
      const home = { addEventListener() {} };
      const document = {
        body: { dataset: { storeBasePath: base } },
        querySelector: (selector) => selector === "[data-home-tab]" ? home : null
      };
      const sessionStorage = {
        getItem: () => JSON.stringify({ url: saved, y: 25 }),
        removeItem() {}
      };
      vm.runInNewContext(fs.readFileSync(file, "utf8"), {
        window: { storeStorageKey: (key) => key, addEventListener() {} },
        location: new URL("https://shop.test/cart"), URL, document, sessionStorage
      });
      assert.equal(home.href, expected);
    });
  }

  function setup() {
    const listeners = {};
    const window = {
      storeStorageKey: (key) => key,
      addEventListener: (type, handler) => { listeners[type] = handler; }
    };
    const location = new URL("https://shop.test/?category=1");
    vm.runInNewContext(fs.readFileSync(file, "utf8"), {
      window, location, URL, document: { querySelector: () => null }
    });
    return {
      reset: () => listeners.pageshow(),
      click(href, options = {}, attributes = {}) {
        const link = {
          href: new URL(href, location).href,
          target: attributes.target || "",
          hasAttribute: (name) => name === "download" && Boolean(attributes.download),
          getAttribute: () => href
        };
        const event = {
          button: 0, defaultPrevented: false,
          target: { closest: () => link },
          preventDefault() { this.defaultPrevented = true; },
          ...options
        };
        listeners.click(event);
        return event.defaultPrevented;
      }
    };
  }

  test(`${file}: first click proceeds immediately; 50 repeats cannot restart it`, () => {
    const page = setup();
    assert.equal(page.click("/cart"), false);
    for (let i = 0; i < 50; i++) assert.equal(page.click("/cart"), true);
    assert.equal(page.click("/favorites"), false);
    assert.equal(page.click("/favorites"), true);
    assert.equal(page.click("/cart"), false);
  });

  test(`${file}: back/forward restoration permits the same destination again`, () => {
    const page = setup();
    page.click("/cart");
    page.reset();
    assert.equal(page.click("/cart"), false);
  });

  test(`${file}: custom handlers, modified clicks and special links do not lock navigation`, () => {
    for (const options of [{ ctrlKey: true }, { metaKey: true }, { shiftKey: true }, { altKey: true }, { button: 1 }, { defaultPrevented: true }]) {
      const page = setup();
      page.click("/cart", options);
      assert.equal(page.click("/cart"), false);
    }
    for (const attributes of [{ target: "_blank" }, { download: true }]) {
      const page = setup();
      assert.equal(page.click("/cart", {}, attributes), false);
      assert.equal(page.click("/cart"), false);
    }
    const page = setup();
    for (const href of ["#details", "https://other.test/cart", "mailto:shop@example.test"]) {
      assert.equal(page.click(href), false);
      assert.equal(page.click(href), false);
    }
  });
}
