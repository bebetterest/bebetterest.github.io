// Exercise the real launcher handshake using only the disposable site's OS account.
const assert = require("node:assert/strict");
const { execFileSync } = require("node:child_process");
const { expect } = require("@playwright/test");

module.exports = async function unlock(page, origin, project) {
  const health = await (await fetch(origin + "/api/health")).json();
  assert.deepEqual(Object.keys(health).sort(), ["app", "instance", "version"]);
  assert.equal(health.app, "yujianli-writing-desk");
  assert.equal(health.version, 3);
  await page.goto(origin);
  await expect(page.locator("#lock-screen")).toBeVisible();
  await expect(page.locator("#editor")).toBeHidden();
  for (const resource of ["list", "trash"]) {
    const res = await fetch(origin + "/api/" + resource);
    assert.equal(res.status, 403);
    assert.equal(res.headers.get("cache-control"), "no-store");
    assert.equal(res.headers.get("cross-origin-resource-policy"), "same-origin");
    assert.equal(res.headers.get("access-control-allow-origin"), null);
  }
  const post = (name, data, headers = {}) =>
    fetch(origin + "/api/" + name, {
      method: "POST",
      headers: { Origin: origin, "Content-Type": "application/json", ...headers },
      body: JSON.stringify(data),
    });
  for (const name of ["read", "save", "history", "stop", "release", "prepare", "preview", "translation", "trash", "restore"]) {
    assert.equal((await post(name, {})).status, 403);
  }
  const ticket = execFileSync("ruby", ["-r./bin/blog_tools/access", "-e", "print Blog::Access.issue(ARGV.fetch(0))", health.instance], {
    cwd: project,
    encoding: "utf8",
  });
  assert.equal((await post("session", { ticket }, { Origin: "https://example.invalid" })).status, 403);
  assert.equal((await post("session", { ticket }, { "Sec-Fetch-Site": "same-site" })).status, 403);
  await page.goto("about:blank");
  await page.goto(origin + "/#unlock=" + ticket);
  await expect(page.locator("#lock-screen")).toBeHidden();
  assert.equal(page.url(), origin + "/");
  await expect(page.frameLocator("#preview").locator("#markdown-content")).toBeVisible({ timeout: 25000 });
  await page.reload();
  await expect(page.locator("#lock-screen")).toBeHidden();
  const session = await page.evaluate(() => sessionStorage.getItem("desk-session"));
  const headers = { "X-Desk-Session": session };
  assert.equal((await post("read", {}, headers)).status, 200);
  assert.equal((await post("read", {}, { ...headers, Origin: "https://example.invalid" })).status, 403);
  assert.equal((await post("read", {}, { ...headers, "Content-Type": "text/plain" })).status, 403);
  assert.equal((await fetch(origin + "/api/list", { headers: { ...headers, "Sec-Fetch-Site": "cross-site" } })).status, 403);
  assert.equal((await post("session", { ticket })).status, 403);
  const unauthorized = await page.context().newPage();
  await unauthorized.goto(origin);
  await expect(unauthorized.locator("#lock-screen")).toBeVisible();
  await unauthorized.close();
};
