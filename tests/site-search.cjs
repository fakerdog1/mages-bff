// Run from the project root with Playwright and Chromium installed.
// Set SITE_ORIGIN to exercise a deployed copy. Both modes block third-party requests.
const {chromium} = require(process.env.PLAYWRIGHT_DIR || "playwright");
const path = require("node:path");
const assert = require("node:assert/strict");
const origin = process.env.SITE_ORIGIN || "https://preview.invalid";
async function open(browser, width) {
  const page = await browser.newPage({viewport: {width, height: 850}, reducedMotion: "reduce",
    permissions: ["clipboard-read", "clipboard-write"]});
  page.setDefaultTimeout(10000);
  await page.route("**/*", route => {
    const url = new URL(route.request().url());
    if (url.origin !== origin) return route.abort();
    return process.env.SITE_ORIGIN ? route.continue() :
      route.fulfill({path: path.join(process.env.SITE_DIR || "site", url.pathname)});
  });
  return page;
}

async function check(browser, fr, width) {
  const page = await open(browser, width);
  const errors = [];
  page.on("pageerror", e => errors.push(e.message));
  const base = origin + (fr ? "/fr/" : "/");
  const fits = async () => assert.ok(await page.evaluate(() =>
    document.documentElement.scrollWidth <= innerWidth), "Horizontal scrolling at " + width);
  await page.goto(base + "features.html");
  await page.keyboard.press("/");
  const search = page.locator(".feature-field input");
  assert.ok(await search.evaluate(el => el === document.activeElement));
  const results = page.locator(".feature-results a");
  for (const [query, expected] of [
    ["!ench", "#ench-browse"], [fr ? "!panier" : "!cart", "#ench-cart"],
    [fr ? "ecoute" : "inv auto", fr ? "#desk-listening" : "#desk-group"],
    ["stream audit bff", "#desk-audit"], [fr ? "simulatuer" : "enchant buidler", "#ench-browse"]
  ]) {
    await search.fill(query);
    assert.equal(await results.first().getAttribute("href"), expected, query);
  }
  await search.fill(fr ? "portial" : "poratl");
  assert.ok((await results.evaluateAll(links => links.map(l => l.hash))).includes("#mage-reading"));
  await fits();
  await search.press("ArrowDown");
  assert.ok(await results.first().evaluate(el => el === document.activeElement));
  await page.keyboard.press("Escape");
  assert.equal(await search.inputValue(), "");
  await search.fill("zzzzzqxxxx");
  assert.equal(await results.count(), 0);
  assert.ok(await page.isVisible(".feature-results"));
  await page.click(".feature-field button");
  assert.ok(await page.isHidden(".feature-results"));
  await search.fill("!ench");
  await search.press("Enter");
  await page.waitForURL(base + "features.html#ench-browse");
  await page.click('a[href="ench.html#builder"]');
  await page.waitForSelector("#ec-preview");
  await fits();
  // Compare the deployed commands with the addon's full-book parser, without any game logs.
  if (width === 1340) {
    const rows = require("node:child_process").execFileSync("lua5.1", ["site-tools/whisper-catalog.lua"], {encoding: "utf8"});
    const commands = rows.trim().split("\n").map(row => {
      const fields = row.split("\t");
      const i = fr ? 9 : 5;
      return [fields[0], fields[i], fields[i + 1]];
    });
    const checked = await page.evaluate(lang => {
      const input = document.getElementById("ec-search");
      const select = document.getElementById("ec-recipe");
      return window.bffWhispers.recipes.map(recipe => {
        input.value = recipe.lookup[lang];
        input.dispatchEvent(new Event("input"));
        return [select.value, document.getElementById("ec-lookup").textContent,
          document.getElementById("ec-add").textContent.replace(/ 1$/, "")];
      });
    }, Number(fr));
    assert.deepEqual(checked, commands);
    await page.fill("#ec-search", "");
    await page.selectOption("#ec-recipe", "20031");
  }
  const recipe = page.locator("#ec-recipe");
  const find = page.locator("#ec-search");
  assert.equal(await recipe.inputValue(), "20031");
  assert.equal(await page.textContent("#ec-lookup"), fr ? "!arme dégâts 5" : "!weapon dmg 5");
  await page.click('#builder [data-step="1"]');
  const line = fr ? "!ajouter arme 5 dégâts 2" : "!add weapon 5 dmg 2";
  assert.equal(await page.textContent("#ec-add"), line);
  await page.click(".ec-add-line .ec-copy");
  await page.waitForFunction(() => document.getElementById("ec-feedback").textContent);
  assert.equal(await page.evaluate(() => navigator.clipboard.readText()), line);
  const amounts = selector => page.locator(selector + " .ec-sum li strong").allTextContents();
  assert.deepEqual(await amounts("#builder"), ["4", "20"]);
  await page.click("#ec-include");
  await page.click("#ec-include");
  assert.deepEqual(await amounts("#example"), ["6", "30"]);
  assert.equal(await page.locator(".ec-picks li").count(), 1);
  await page.selectOption("#ec-slot", "boots");
  await find.fill("agi 5");
  assert.equal(await recipe.inputValue(), "13935");
  assert.equal(await page.inputValue("#ec-slot"), "boots");
  await page.click("#ec-include");
  assert.deepEqual(await amounts("#example"), ["6", "30", "1"]);
  await page.click('.ec-picks li:last-child [data-step="-1"]');
  assert.equal(await page.textContent("#ec-count"), "3 / 12");
  await find.fill("zzzzqx");
  assert.ok(await page.isVisible("#ec-none") && await page.isHidden("#ec-preview"));
  await find.fill("");
  await page.selectOption("#ec-slot", "");
  await find.fill(fr ? "degats arme 5" : "dmg wepaon 5");
  assert.equal(await recipe.inputValue(), "20031");
  await page.click(".ec-reset:visible");
  await page.click(".ec-reset:visible");
  assert.deepEqual((await amounts("#example")).sort(), ["2", "2", "4"]);
  for (let n = 4; n < 12; n++) await page.click('.ec-picks li:first-child [data-step="1"]');
  assert.ok(await page.isDisabled("#ec-include") && await page.isVisible("#ec-full"));
  await page.click(".ec-reset:visible");
  assert.ok(await page.isVisible("#ec-empty"));
  await find.fill("");
  await recipe.selectOption("1213616");
  assert.ok(await page.isVisible("#ec-unknown"));
  await fits();
  assert.deepEqual(errors, []);
  console.log(fr ? "FR" : "EN", width, "passed");
  await page.close();
}

(async () => {
  const browser = await chromium.launch();
  try {
    for (const width of [1340, 360]) for (const fr of [false, true]) await check(browser, fr, width);
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
