// End-to-end writing workflow in a disposable site. Never edit the user's drafts.
const { chromium, expect } = require("@playwright/test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawn, execFileSync } = require("node:child_process");
const { once } = require("node:events");

async function test() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "writing-test-"));
  const port = Number(process.env.BLOG_TEST_PORT || 14092);
  const origin = "http://127.0.0.1:" + port;
  const options = { cwd: dir, env: { ...process.env, BUNDLE_PATH: path.resolve("vendor/bundle") } };
  const run = (...args) => execFileSync("bin/blog", args, { ...options, encoding: "utf8" }).trim();
  const file = (p) => path.join(dir, p);
  let server, browser;
  try {
    for (const name of [
      "Gemfile",
      "Gemfile.lock",
      "bin/blog",
      "bin/blog_tools",
      "test/integration_personal_site.rb",
      "assets",
      "_config.yml",
      "_plugins",
      "_pages",
      "_data",
      "_bibliography",
      "robots.txt",
    ]) {
      fs.cpSync(name, file(name), { recursive: true });
    }
    server = spawn("bin/blog", ["serve", "--port", String(port)], options);
    server.stderr.pipe(process.stderr);
    const [line] = await once(server.stdout, "data", { signal: AbortSignal.timeout(25000) });
    assert.ok(line.toString().includes(origin));
    assert.equal((await fetch(origin + "/api/new", { method: "POST", headers: { "Content-Type": "application/json" }, body: "{}" })).status, 403);
    browser = await chromium.launch({ headless: true, executablePath: process.env.CHROME_PATH || undefined });
    const context = await browser.newContext({ viewport: { width: 1440, height: 900 }, serviceWorkers: "block" });
    const page = await context.newPage();
    const external = [];
    await page.context().route(/^https?:/, (r) => {
      const host = new URL(r.request().url()).hostname;
      if (host === "127.0.0.1") return r.continue();
      external.push(host);
      return r.abort();
    });
    const errors = [];
    page.on("pageerror", (e) => errors.push(e.message));
    const $ = (s) => page.locator(s);
    const rendered = page.frameLocator("#preview").locator("#markdown-content");
    const waitForPreview = (text) => expect(rendered).toContainText(text, { timeout: 20000 });
    const screenshot = async (name) => {
      const output = process.env.BLOG_SCREENSHOTS;
      if (output && fs.existsSync(output)) {
        await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))));
        await page.screenshot({ path: path.join(output, name + ".png"), animations: "disabled" });
      }
    };
    await require("./blog-session.cjs")(page, origin, dir);
    await waitForPreview("一个好问题");
    const firstLink = await $("#open").getAttribute("href");
    assert.match(firstLink, /\/preview\/[a-f0-9]{48}\/blog\//);
    const localPage = await fetch(firstLink);
    assert.equal(localPage.status, 200);
    assert.match(localPage.headers.get("content-security-policy"), /script-src 'nonce-/);
    assert.equal(localPage.headers.get("referrer-policy"), "no-referrer");
    for (const location of ["/blog/", "/", "/feed.xml"]) {
      assert.equal((await fetch(new URL(location, firstLink))).status, 404);
    }
    assert.equal((await fetch(firstLink.split("/blog/")[0] + "/feed.xml")).status, 404);
    assert(await rendered.evaluate(() => Array.from(document.styleSheets).some((s) => !!s.href && s.cssRules.length > 0)));
    await screenshot("home");
    await $("#manage").click();
    await expect($("#sample-import")).toBeVisible();
    await expect($("#plan-publish")).toBeHidden();
    await $('[data-close="publication"]').click();
    await page.setViewportSize({ width: 1280, height: 720 });
    await screenshot("laptop");
    await page.setViewportSize({ width: 390, height: 844 });
    await expect($("#body")).toBeVisible();
    await expect($("#editor footer")).toBeInViewport();
    await screenshot("mobile");
    await page.setViewportSize({ width: 1440, height: 900 });
    await expect($("#reader")).toBeVisible();
    await $("#focus").click();
    await expect($("#reader")).toBeHidden();
    await expect($("#body")).toBeVisible();
    await screenshot("focus");
    await page.keyboard.press("Escape");
    await expect($("#reader")).toBeVisible();
    await $("#typography").click();
    await $("#larger").click();
    await expect($("#body")).toHaveCSS("font-size", "17px");
    await $("#smaller").click();
    await page.keyboard.press("Escape");
    await $("#more").click();
    await expect($("#formats")).toBeInViewport();
    await screenshot("formats");
    await $('[data-format="table"]').click();
    await expect($("#body")).toHaveValue(/\| --- \| --- \|/);
    await $("#body").press("ControlOrMeta+z");
    await expect($("#body")).not.toHaveValue(/\| --- \| --- \|/);

    // Moving focus into the picker must not lose the insertion point in the article.
    const sample = await $("#body").inputValue();
    assert(sample.includes("一个好问题"));
    const caret = sample.indexOf("一个好问题") + "一个好问题".length;
    await $("#body").focus();
    await $("#body").evaluate((el, index) => el.setSelectionRange(index, index), caret);
    await $("#emoji").click();
    await expect($("#emoji-picker")).toBeVisible();
    await screenshot("emoji");
    const rocket = $("#emoji-grid button").filter({ hasText: "🚀" });
    await $("#emoji-search").fill("rocket");
    await expect(rocket).toBeVisible();
    await $("#emoji-search").fill("火箭");
    await rocket.click();
    await expect($("#emoji-picker")).toBeHidden();
    await expect($("#body")).toHaveValue(sample.slice(0, caret) + "🚀" + sample.slice(caret));
    await waitForPreview("一个好问题🚀");
    assert.equal((await fetch(firstLink)).status, 404);
    const long = Array.from({ length: 100 }, (_, i) => "第 " + i + " 段内容。").join("\n\n");
    await $("#body").fill(long);
    await waitForPreview("第 99 段");
    const previewScroll = () => rendered.evaluate(() => window.scrollY);
    await $("#body").evaluate((node) => {
      node.scrollTop = (node.scrollHeight - node.clientHeight) / 2;
    });
    await expect.poll(previewScroll).toBeGreaterThan(200);
    await $("#body").evaluate((node) => {
      node.value += "\n\n新的结尾";
      node.dispatchEvent(new Event("input"));
    });
    await waitForPreview("新的结尾");
    await expect.poll(previewScroll).toBeGreaterThan(200);
    assert.deepEqual(JSON.parse(run("list", "--json")), []);
    await $("#body").fill(sample);
    await $("#create").click();
    await $("#new-title").fill("第一篇手记");
    await $("#slug").fill("笔记");
    await screenshot("new");
    await $("#submit").click();
    await expect($("#title")).toHaveValue("第一篇手记");
    const draft = JSON.parse(run("list", "--json"))[0].path;
    const read = () => fs.readFileSync(file(draft), "utf8");
    const autosave = $("#autosave");
    const initial = read();
    await expect($("#body")).toHaveValue("");
    // A pending IME composition must not be flushed, even after a long pause.
    await $("#body").evaluate((node) => {
      node.dispatchEvent(new CompositionEvent("compositionstart"));
      node.value = "临时拼音";
      node.dispatchEvent(new InputEvent("input", { isComposing: true }));
    });
    await page.waitForTimeout(1800);
    assert.equal(read(), initial);
    await $("#body").evaluate((node) => {
      node.value = "";
      node.dispatchEvent(new CompositionEvent("compositionend"));
    });
    await expect(autosave).toHaveAttribute("aria-checked", "true");
    await autosave.click();
    await expect(autosave).toHaveAttribute("aria-checked", "false");
    await autosave.click();
    await expect(autosave).toHaveAttribute("aria-checked", "true");
    const write = async (body) => {
      await $("#body").fill(body);
      await expect.poll(read, { timeout: 8500 }).toContain(body);
      await expect($("#status")).toContainText("自动保存到本机");
      return read();
    };
    const first = "## 观察\n\n记录一次实验。";
    const second = "## 发现\n\n补上了新的证据。";
    const before = await write(first);
    const after = await write(second);
    await waitForPreview("补上了新的证据");
    await screenshot("draft");
    const restore = async (current, previous, body) => {
      await $("#history").click();
      await expect($("#versions")).toBeVisible();
      await expect($("#snapshots button").first()).toBeVisible();
      await expect.poll(() => $("#version-source").textContent()).toBe(previous);
      assert.equal(read(), current);
      await screenshot(body === first ? "history" : "history-restored");
      await $("#compare").click();
      await expect.poll(() => $("#version-source").textContent()).toBe(current);
      await expect($("#restore")).toBeDisabled();
      await $("#compare").click();
      await expect($("#restore")).toBeEnabled();
      page.once("dialog", (dialog) => dialog.accept());
      await $("#restore").click();
      await expect($("#versions")).toBeHidden();
      await expect($("#body")).toHaveValue(body);
      assert.equal(read(), previous);
    };
    await restore(after, before, first);
    await restore(before, after, second);

    // An external save during the debounce window must not lose either writer's edits.
    await expect(autosave).toHaveAttribute("aria-checked", "true");
    await $("#body").fill("尚未保存的新段落");
    fs.appendFileSync(file(draft), "\n\n来自另一位作者");
    await expect($("#reload")).toBeVisible({ timeout: 8500 });
    await expect($("#copy-draft")).toBeVisible();
    await expect($("#body")).toHaveValue("尚未保存的新段落");
    assert.equal(read(), after + "\n\n来自另一位作者");
    page.once("dialog", (dialog) => dialog.accept());
    await $("#reload").click();
    await expect($("#body")).toHaveValue(/来自另一位作者/);
    await autosave.click();
    await expect(autosave).toHaveAttribute("aria-checked", "false");
    await $("#body").fill("## 一个问题\n\n本机**预览**");
    await waitForPreview("本机预览");
    assert(!read().includes("本机"));
    await $("#body").press("Control+s");
    await expect($("#status")).toHaveText("已保存到本机");
    assert(read().includes("本机**预览**"));
    const other = run("new", "另一篇草稿", "--slug", "private-note");
    fs.appendFileSync(file(other), "not-for-preview");
    fs.appendFileSync(file(draft), "\n\n来自编辑器");
    await expect($("#body")).toHaveValue(/来自编辑器/, { timeout: 8500 });
    await waitForPreview("来自编辑器");
    const blog = await (await fetch(await $("#blog").getAttribute("href"))).text();
    assert(blog.includes("第一篇手记") && !blog.includes("另一篇草稿"));
    // Request a standalone snapshot without touching the original or invoking a translation provider.
    if ((await autosave.getAttribute("aria-checked")) === "true") await autosave.click();
    await expect(autosave).toHaveAttribute("aria-checked", "false");
    const saved = read();
    await expect($("#editor")).toHaveAttribute("translate", "no");
    await expect($("#library")).toHaveAttribute("translate", "no");
    await $("#settings").click();
    const originalYaml = await $("#yaml").inputValue();
    await $("#yaml").fill(originalYaml + '\nlang: en\nprivate_note: "editor-only"');
    await $("#settings").click();
    await $("#body").fill(
      "An **unsaved** passage with `code` and $$x^2$$.\n\n~~~\nconst n = 1;\n~~~\n\n![illustration](https://example.invalid/img.png)"
    );
    await waitForPreview("An unsaved passage");
    await expect(page.frameLocator("#preview").locator("script:not([nonce]), img[src^=http], iframe, base, link[href^=http]")).toHaveCount(0);
    await $("#translate").click();
    const link = $("#open-translation");
    await expect(link).toHaveAttribute("href", /\/translate\/[a-f0-9]+$/, { timeout: 12000 });
    const url = await link.getAttribute("href");
    assert.notEqual(new URL(url).origin, origin);
    const popup = page.waitForEvent("popup");
    await link.click();
    const article = await popup;
    await expect(article.locator("main article h1")).toHaveText("第一篇手记");
    await expect(article.locator("html")).toHaveAttribute("lang", "en");
    await expect(article.locator("article p").first()).toContainText("An unsaved passage");
    await expect(article.locator("pre.notranslate, code.notranslate, span.notranslate")).toHaveCount(3);
    await expect(article.locator("textarea, iframe, nav, script, img, input, button")).toHaveCount(0);
    assert(!/editor-only|private-note|另一篇草稿|not-for-preview|example\.invalid/.test(await article.content()));
    assert.equal(saved, read());
    await $("#close-translation").click();
    await $("#settings").click();
    await $("#yaml").fill(originalYaml);
    await $("#settings").click();
    await $("#body").fill("新的内容");
    await waitForPreview("新的内容");
    await expect(article.locator("article")).toContainText("An unsaved passage");
    await article.close();
    await $("#translate").click();
    await expect(link).toHaveAttribute("href", /\/translate\/[a-f0-9]+$/, { timeout: 12000 });
    const updated = await link.getAttribute("href");
    assert.notEqual(updated, url);
    assert.equal((await fetch(url)).status, 404);
    const snapshot = await fetch(updated);
    assert.equal(snapshot.headers.get("cache-control"), "no-store");
    const content = await snapshot.text();
    assert(content.includes("新的内容") && !content.includes('lang="en"'));
    await $("#close-translation").click();
    await $("#body").fill("浏览器未保存");
    fs.appendFileSync(file(draft), "\n\n外部修改");
    await $("#save").click();
    await expect($("#reload")).toBeVisible();
    assert(read().endsWith("外部修改"));
    await $("#copy-draft").click();
    await $("#slug").fill("saved-copy");
    await $("#submit").click();
    await expect($("#dialog")).toBeHidden();
    const copy = JSON.parse(run("list", "--json")).find((item) => item.path.endsWith("-saved-copy.md"));
    assert(fs.readFileSync(file(copy.path), "utf8").includes("浏览器未保存"));
    assert(read().endsWith("外部修改"));
    await page.goto(origin + "/?file=" + encodeURIComponent(draft));
    await expect($("#body")).toHaveValue(/外部修改/);
    await $("#autosave").click();
    await $("#body").fill("重新载入前");
    fs.appendFileSync(file(draft), "\n\n再次外部修改");
    await $("#save").click();
    await expect($("#reload")).toBeVisible();
    page.once("dialog", (d) => d.accept());
    await $("#reload").click();
    await expect($("#body")).toHaveValue(/外部修改/);
    await $("#body").fill("![失效的图](/assets/missing-image.png)");
    await $("#check").click();
    await expect($("#message")).toContainText("missing local target", { timeout: 14000 });
    await $("#body").fill("## 更新后的正文\n\n第二版。");
    await $("#save").click();
    await expect($("#status")).toHaveText("已保存到本机");
    page.once("dialog", (d) => d.accept());
    await $("#ready").click();
    await expect($("#kind")).toHaveText("文章", { timeout: 15000 });
    await expect(autosave).toHaveAttribute("aria-checked", "false");
    assert(!fs.existsSync(file(draft)));
    const post = draft.replace("_drafts", "_posts");
    await $("#title").fill("改过的标题");
    await $("#save").click();
    await expect($("#status")).toHaveText("已保存到本机");
    assert(fs.readFileSync(file(post), "utf8").includes("改过的标题"));
    assert(run("check", post).includes("检查通过"));
    assert(fs.existsSync(file(other)) && !fs.existsSync(file("_site")));
    for (const width of [1024, 680, 390, 320]) {
      await page.setViewportSize({ width, height: 760 });
      assert(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth), "overflow at " + width);
    }
    await $('[data-view="preview"]').click();
    await waitForPreview("第二版");
    await expect($("#translate")).toBeVisible();
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth));
    await page.setViewportSize({ width: 1440, height: 900 });
    await expect($("#stop")).toBeVisible();
    page.once("dialog", (d) => d.accept());
    const exit = once(server, "exit", { signal: AbortSignal.timeout(15000) });
    await $("#stop").click();
    await expect($("#stopped")).toBeVisible();
    assert.deepEqual(errors, []);
    assert.deepEqual(external, []);
    await page.context().close();
    assert.equal((await exit)[0], 0);
  } finally {
    await browser?.close();
    if (server && server.exitCode === null && server.signalCode === null) {
      const done = once(server, "exit");
      server.kill("SIGTERM");
      await done;
    }
    fs.rmSync(dir, { recursive: true, force: true });
  }
  console.log(
    "PASS: private session, local requests, focus, emoji, autosave, history, isolation, translation, preview, conflicts, links, promotion, updates, narrow screens and shutdown."
  );
}
test().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
