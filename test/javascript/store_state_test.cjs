const test = require("node:test");
const assert = require("node:assert/strict");
const vm = require("node:vm");
const fs = require("node:fs");
const source = fs.readFileSync("public/store-state.js", "utf8");
function storage(values = {}) {
  const data = new Map(Object.entries(values));
  return {
    getItem: (key) => data.get(key) ?? null,
    setItem: (key, value) => data.set(key, String(value)),
    removeItem: (key) => data.delete(key)
  };
}
function create(id, legacy, localStorage, sessionStorage = storage()) {
  const window = { localStorage, sessionStorage };
  vm.runInNewContext(source, { window, document: { body: { dataset: { storeId: id, legacyStore: String(legacy) } } } });
  return window;
}
test("store keys isolate carts, favorites and home position", () => {
  const local = storage();
  const first = create("1", false, local);
  const second = create("2", false, local);
  for (const base of ["store-cart:v1", "store-favorites:v1", "store-home-state:v1"]) {
    const firstKey = first.storeStorageKey(base);
    local.setItem(firstKey, "first-store");
    assert.notEqual(second.storeStorageKey(base), firstKey);
    assert.equal(local.getItem(second.storeStorageKey(base)), null);
  }
});
test("legacy data migrate only into the original store and only once", () => {
  const local = storage({ "store-cart:v1": "old-cart" });
  const other = create("2", false, local);
  assert.equal(local.getItem(other.storeStorageKey("store-cart:v1")), null);
  const original = create("1", true, local);
  const key = original.storeStorageKey("store-cart:v1");
  assert.equal(local.getItem(key), "old-cart");
  assert.equal(local.getItem("store-cart:v1"), null);
  local.setItem(key, "new-cart");
  original.storeStorageKey("store-cart:v1");
  assert.equal(local.getItem(key), "new-cart");
});
test("session navigation state is separate from persistent cart state", () => {
  const session = storage({ "catalog-position": "old-position" });
  const window = create("1", true, storage(), session);
  const key = window.storeStorageKey("catalog-position", "session");
  assert.equal(session.getItem(key), "old-position");
  assert.equal(window.localStorage.getItem(key), null);
});
test("unavailable browser storage does not break initialization", () => {
  const window = create("1", true, storage());
  Object.defineProperty(window, "localStorage", { get() { throw new Error("blocked"); } });
  assert.equal(window.storeStorageKey("store-cart:v1"), "store-cart:v1:store:1");
});
