// Exercise real Jekyll builds and Git pushes in a disposable site. Only the
// expected remote and the GitHub Actions status lookup are replaced.
const { chromium, expect } = require("@playwright/test");
const assert = require("node:assert/strict");
const { execFileSync, spawn } = require("node:child_process");
const { once } = require("node:events");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

async function test() {
  const root = path.resolve(__dirname, "..");
  const tmp = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "publishing-test-")));
  const site = path.join(tmp, "site");
  const bare = path.join(tmp, "origin.git");
  const archive = path.join(tmp, "base.tar");
  const port = Number(process.env.BLOG_TEST_PORT || 14093);
  const origin = "http://127.0.0.1:" + port;
  const env = {
    ...Object.fromEntries(Object.entries(process.env).filter(([key]) => !/^(GIT|BUNDLE)_/.test(key))),
    BUNDLE_PATH: path.join(root, "vendor/bundle"),
    BUNDLE_DISABLE_VERSION_CHECK: "true",
    GIT_CONFIG_NOSYSTEM: "1",
    GIT_CONFIG_GLOBAL: "/dev/null",
    GIT_ALLOW_PROTOCOL: "file",
    GIT_TERMINAL_PROMPT: "0",
    GIT_AUTHOR_NAME: "Test Writer",
    GIT_AUTHOR_EMAIL: "writer@example.invalid",
    GIT_COMMITTER_NAME: "Test Writer",
    GIT_COMMITTER_EMAIL: "writer@example.invalid",
  };
  const git = (...args) => execFileSync("git", ["-c", "credential.helper=", ...args], { cwd: site, env, encoding: "utf8" }).trim();
  const remote = (...args) => git("--git-dir=" + bare, ...args);
  const head = () => remote("rev-parse", "main");
  let server, browser;
  try {
    fs.mkdirSync(site);
    git("-C", root, "archive", "--format=tar", "--output=" + archive, "HEAD");
    execFileSync("tar", ["-xf", archive, "-C", site], { env });
    git("init", "-q", "-b", "main", "--bare", bare);
    git("init", "-q", "-b", "main");
    git("remote", "add", "origin", bare);
    git("add", "-f", "--", ".");
    git("commit", "-qm", "Test site baseline");
    git("push", "-qu", "origin", "main");
    const base = head();

    // Exercise the checkout's desk and keep unrelated local edits out of every release.
    for (const file of ["bin/blog", "bin/blog_tools"]) {
      fs.cpSync(path.join(root, file), path.join(site, file), { recursive: true });
    }
    fs.appendFileSync(
      path.join(site, "bin/blog_tools/release.rb"),
      `
class Blog::Release
  def status(_sha)
    { state: "success", run: 1 }
  end

  private

  def expected_remote
    File.expand_path("../origin.git")
  end
end
`
    );
    fs.appendFileSync(path.join(site, "README.md"), "\nUnrelated staged edit.\n");
    git("add", "--", "README.md");

    server = spawn("bin/blog", ["serve", "--port", String(port)], { cwd: site, env });
    server.stderr.pipe(process.stderr);
    const [line] = await once(server.stdout, "data", { signal: AbortSignal.timeout(25000) });
    assert(line.toString().includes(origin));

    browser = await chromium.launch({ headless: true, executablePath: process.env.CHROME_PATH || undefined });
    const context = await browser.newContext({ viewport: { width: 1440, height: 900 }, serviceWorkers: "block" });
    await context.route("**/*", (route) => {
      const url = new URL(route.request().url());
      return url.protocol === "http:" && url.hostname === "127.0.0.1" ? route.continue() : route.abort();
    });
    const page = await context.newPage();
    const errors = [];
    page.on("pageerror", (e) => errors.push(e.message));
    const $ = (s) => page.locator(s);
    const screenshot = async (name) => {
      const output = process.env.BLOG_SCREENSHOTS;
      if (output && fs.existsSync(output)) await page.screenshot({ path: path.join(output, name + ".png"), animations: "disabled" });
    };
    const confirm = async (selector) => {
      page.once("dialog", (d) => d.accept());
      await $(selector).click();
    };
    await require("./blog-session.cjs")(page, origin, site);
    await expect($("#body")).not.toHaveValue("");
    await $("#markdown-file").setInputFiles({
      name: "article.md",
      mimeType: "text/markdown",
      buffer: Buffer.from("# 一篇测试\n\n第一版。"),
    });
    await expect($("#new-title")).toHaveValue("一篇测试");
    await $("#slug").fill("publishing-test");
    await $("#submit").click();
    await expect($("#body")).toHaveValue(/第一版。/);
    await expect($("#kind")).toHaveText("本地草稿");
    const draft = await page.evaluate(() => sessionStorage.getItem("desk-file"));
    assert.equal(page.url(), origin + "/");
    assert.match(draft, /^_drafts\/\d{4}-\d{2}-\d{2}-publishing-test\.md$/);
    const post = draft.replace("_drafts/", "_posts/");
    const exists = (file) => fs.existsSync(path.join(site, file));

    async function release(action) {
      const previous = head();
      const removing = action === "unpublish";
      await $("#manage").click();
      await expect($("#publication")).toBeVisible();
      const plan = $(removing ? "#plan-remove" : "#plan-publish");
      await expect(plan).toBeVisible();
      if (action === "publish") await screenshot("publish-menu");
      await plan.click();
      await expect($("#review, #publish-note.error").filter({ visible: true })).toBeVisible({ timeout: 60000 });
      assert(await $("#review").isVisible(), await $("#publish-note").textContent());
      assert.equal(git("rev-parse", "HEAD"), previous);
      assert.equal(head(), previous);
      if (action === "publish") {
        assert.equal(previous, base);
        assert.equal(
          git("cat-file", "--batch-all-objects", "--batch-check=%(objecttype)")
            .split("\n")
            .filter((type) => type === "commit").length,
          1
        );
        await screenshot("publish-review");
        await page.setViewportSize({ width: 390, height: 844 });
        await expect($("#confirm-release")).toBeVisible();
        await screenshot("publish-mobile");
        await page.setViewportSize({ width: 1440, height: 900 });
      }
      await $("#confirm-release").click();
      await expect($("#delivery")).toBeVisible({ timeout: 15000 });
      await expect($("#publication-heading")).toContainText("已推送");
      await expect($("#run-state")).toContainText("成功");
      await expect($("#handoff")).toBeVisible();
      assert((await $("#handoff-text").inputValue()).includes(head()));
      if (action === "publish") await screenshot("publish-sent");
      await $('[data-close="publication"]').click();
      await expect($("#kind")).toHaveText(removing ? "本地草稿" : "文章");
      assert.equal(remote("rev-parse", "main^"), previous);
      assert.equal(git("rev-parse", "HEAD"), head());
      assert.equal(remote("diff", "--name-only", previous, "main"), post);
      assert.equal(git("diff", "--cached", "--name-only"), "README.md");
      assert.equal(exists(draft), removing);
      assert.equal(exists(post), !removing);
      if (removing) assert.equal(remote("diff", "--name-only", base, "main"), "");
      else assert.equal(remote("show", "main:" + post), fs.readFileSync(path.join(site, post), "utf8").trim());
    }

    await release("publish");
    await $("#body").fill("第二版。");
    await $("#save").click();
    await expect($("#status")).toHaveText("已保存到本机");
    await release("update");
    assert(remote("show", "main:" + post).includes("第二版。"));
    await release("unpublish");
    const afterRemoval = head();

    await $("#manage").click();
    await confirm("#trash");
    await expect($("#publication")).toBeHidden();
    assert(!exists(draft));
    await $("#recycle").click();
    await expect($("#bin")).toBeVisible();
    const recover = $("#deleted-list button").first();
    await expect(recover).toBeVisible();
    await screenshot("recycle");
    await recover.click();
    await expect($("#bin")).toBeHidden();
    await expect($("#body")).toHaveValue("第二版。");
    assert(exists(draft));

    await confirm("#ready");
    await expect($("#kind")).toHaveText("文章", { timeout: 15000 });
    await $("#manage").click();
    await confirm("#unready");
    await expect($("#kind")).toHaveText("本地草稿");
    assert(exists(draft) && !exists(post));
    assert.equal(head(), afterRemoval);
    assert.equal(git("rev-parse", "HEAD"), afterRemoval);
    assert.deepEqual(errors, []);
    console.log(
      "PASS: import, review, two real builds per action, local publish/update/unpublish, recycle and local ready/unready. Actions status stubbed."
    );
  } finally {
    await browser?.close();
    if (server && server.exitCode === null) {
      const done = once(server, "exit");
      server.kill("SIGTERM");
      await done;
    }
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}
test().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
