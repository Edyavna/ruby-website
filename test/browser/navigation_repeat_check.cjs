// Isolated Chrome regression; responses are mocked, no Rails server is needed.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const { execFileSync } = require("node:child_process");
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || "playwright");

(async () => {
  const browser = await chromium.launch({ headless: true, channel: "chrome" });
  try {
    const baseline = execFileSync("git", ["show", "c76e005:public/home-navigation.js"], { encoding: "utf8" });
    const cases = [
      ["before fix", baseline],
      ...["public/home-navigation.js", "public/stores/main/home-navigation.js", "public/stores/second/home-navigation.js"]
        .map((file) => [file, fs.readFileSync(file, "utf8")])
    ];
    for (const [name, source] of cases) {
      const context = await browser.newContext();
      const page = await context.newPage();
      let requests = 0;
      const errors = [];
      page.on("pageerror", (error) => errors.push(error.message));
      await page.route("https://navigation.test/**", async (route) => {
        if (new URL(route.request().url()).pathname === "/cart") {
          requests++;
          await new Promise((resolve) => setTimeout(resolve, 1000));
          await route.fulfill({ contentType: "text/html", body: "<h1>Cart</h1>" }).catch(() => {});
        } else {
          await route.fulfill({ contentType: "text/html", body: `
            <a href="/cart">Cart</a>
            <script>window.storeStorageKey = (key) => key;</script>
            <script>${source}</script>
          ` });
        }
      });
      await page.goto("https://navigation.test/");
      await page.evaluate(() => {
        let clicks = 0;
        const timer = setInterval(() => {
          document.querySelector("a").click();
          if (++clicks === 20) clearInterval(timer);
        }, 30);
      });
      await page.waitForURL("**/cart");
      await page.locator("h1").waitFor();
      assert.deepEqual(errors, []);
      if (name === "before fix") assert.ok(requests > 1, `Expected restarted requests, got ${requests}`);
      else assert.equal(requests, 1, name);
      console.log(`${name}: ${requests} document requests for 20 clicks`);
      await context.close();
    }
  } finally {
    await browser.close();
  }
})().catch((error) => { console.error(error); process.exitCode = 1; });

