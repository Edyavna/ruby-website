const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");

function setup({ online = true, succeeds = true } = {}) {
  const handlers = {};
  const timers = new Map();
  const requests = [];
  const images = [];
  let timerId = 0;
  class Image {
    constructor() {
      this.src = "https://shop.example/rails/active_storage/blobs/proxy/signed/photo.jpg";
      this.currentSrc = "";
      this.isConnected = true;
      this.complete = true;
      this.naturalWidth = 0;
      images.push(this);
    }
    getAttribute() { return this.src; }
  }
  const navigator = { onLine: online };
  const context = {
    HTMLImageElement: Image, URL, AbortController, navigator,
    location: { origin: "https://shop.example", href: "https://shop.example/products/1" },
    document: {
      addEventListener: (name, callback) => { handlers[name] = callback; },
      querySelectorAll: () => images
    },
    window: { addEventListener: (name, callback) => { handlers[name] = callback; } },
    setTimeout: (callback, delay) => { timers.set(++timerId, { callback, delay }); return timerId; },
    clearTimeout: (id) => timers.delete(id),
    fetch: async (url, options) => {
      requests.push({ url, options });
      return {
        ok: true,
        headers: { get: () => succeeds ? "image/jpeg" : "text/html" },
        blob: async () => ({})
      };
    }
  };
  vm.runInNewContext(fs.readFileSync(path.join(__dirname, "../../public/store-images.js"), "utf8"), context);
  const runRetry = async () => {
    const entry = [...timers].find(([, timer]) => timer.delay < 8000);
    assert.ok(entry, "a retry should be scheduled");
    timers.delete(entry[0]);
    await entry[1].callback();
  };
  return { Image, handlers, timers, requests, navigator, runRetry };
}

test("failed images warm the same URL without cache-busting or duplicate requests", async () => {
  const state = setup();
  const image = new state.Image();
  state.handlers.error({ target: image });
  state.handlers.error({ target: image });
  assert.equal(state.timers.size, 1);
  await state.runRetry();
  assert.equal(state.requests.length, 1);
  assert.equal(state.requests[0].url, image.src);
  assert.equal(state.requests[0].options.cache, "reload");
  assert.equal(state.timers.size, 0);
});

test("a tunnel HTML warning is not accepted as an image and retries are bounded", async () => {
  const state = setup({ succeeds: false });
  const image = new state.Image();
  state.handlers.error({ target: image });
  await state.runRetry();
  await state.runRetry();
  assert.equal(state.requests.length, 2);
  assert.equal(state.timers.size, 0);
});

test("reconnection retries failed images but leaves loaded photos alone", async () => {
  const state = setup({ online: false });
  const failed = new state.Image();
  const loaded = new state.Image();
  loaded.naturalWidth = 500;
  state.handlers.error({ target: failed });
  assert.equal(state.timers.size, 0);
  state.navigator.onLine = true;
  state.handlers.online();
  await state.runRetry();
  assert.equal(state.requests.length, 1);
});

test("a removed image or changed source does not receive a stale retry", async () => {
  const state = setup();
  const image = new state.Image();
  state.handlers.error({ target: image });
  image.src = "https://shop.example/replacement.jpg";
  await state.runRetry();
  assert.equal(state.requests.length, 0);
  state.handlers.error({ target: image });
  image.isConnected = false;
  await state.runRetry();
  assert.equal(state.requests.length, 0);
});
