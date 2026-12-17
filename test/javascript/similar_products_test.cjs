const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");

for (const dir of ["public", "public/stores/main", "public/stores/second"]) {
  test(`${dir}: similar products adapt to width, scroll and reduced motion`, () => {
    const button = (direction) => ({
      dataset: { direction },
      getAttribute(name) { return this[name]; },
      setAttribute(name, value) { this[name] = value; }
    });
    const previous = button("-1");
    const next = button("1");
    const controls = {
      querySelectorAll: () => [previous, next],
      addEventListener(name, callback) { this[name] = callback; }
    };
    const list = {
      closest: () => ({ querySelector: () => controls }),
      children: [{ offsetLeft: 10 }, { offsetLeft: 180 }],
      scrollWidth: 500, clientWidth: 500, scrollLeft: 0,
      addEventListener(name, callback) { this[name] = callback; },
      scrollBy({ left, behavior }) {
        assert.equal(behavior, "instant");
        this.scrollLeft += left;
        this.scroll();
      }
    };
    const document = { querySelectorAll: () => [], getElementById: () => list };
    class ResizeObserver {
      constructor(update) { this.update = update; }
      observe(element) { element.resize = this.update; }
    }
    vm.runInNewContext(fs.readFileSync(dir + "/product-details.js", "utf8"), {
      document, ResizeObserver, matchMedia: () => ({ matches: true })
    });
    const click = (target) => controls.click({ target: { closest: () => target } });
    assert.equal(controls.hidden, true);
    list.clientWidth = 330;
    list.resize();
    assert.equal(controls.hidden, false);
    click(previous);
    assert.equal(list.scrollLeft, 0);
    click(next);
    assert.equal(list.scrollLeft, 170);
    assert.equal(next["aria-disabled"], "true");
    click(next);
    assert.equal(list.scrollLeft, 170);
    click(previous);
    assert.equal(list.scrollLeft, 0);
    list.scrollLeft = 100;
    list.scroll();
    assert.equal(previous["aria-disabled"], "false");
    assert.equal(next["aria-disabled"], "false");
  });
}