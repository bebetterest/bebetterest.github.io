"use strict";

let ticket = new URLSearchParams(location.hash.slice(1)).get("unlock");
const requestedFile = new URLSearchParams(location.search).get("file");
if (location.hash || location.search) history.replaceState(null, "", "/");
let session;
const $ = (id) => document.getElementById(id);
const narrow = matchMedia("(max-width: 790px)");
const drawer = matchMedia("(max-width: 1150px)");
const editor = $("body"),
  title = $("title"),
  yaml = $("yaml");
let file,
  posts = [],
  today,
  timer,
  latest = 0,
  busy = false,
  saving = false;
let dirty = false,
  copying = false,
  conflict = false;
const draft = (p) => p.path?.startsWith("_drafts/");
const mode = () => document.body.dataset.mode;

let auto = false,
  autoTimer,
  lastAuto = false,
  composing = false,
  reading = false;
let delimiters = [],
  focusLayout;
const modalOpen = () => document.querySelector("dialog[open]");
const el = (tag, content = "") => {
  const node = document.createElement(tag);
  node.textContent = content;
  return node;
};

async function api(name, body) {
  const headers = {};
  if (body) headers["Content-Type"] = "application/json";
  if (session && name !== "session") headers["X-Desk-Session"] = session;
  const response = await fetch("/api/" + name, {
    method: body ? "POST" : "GET",
    mode: "same-origin",
    credentials: "omit",
    redirect: "error",
    cache: "no-store",
    referrerPolicy: "no-referrer",
    headers,
    body: body && JSON.stringify(body),
  });
  if (!response.headers.get("Content-Type")?.includes("application/json")) throw new Error("本地服务不可用，请检查启动窗口。");
  const result = await response.json();
  if (!response.ok) throw Object.assign(new Error(result.error), { conflict: response.status === 409 });
  return result;
}

function notify(text, error = false) {
  if (conflict) {
    text = "磁盘上的文件已更改或移走。已暂停保存，请另存副本或重新载入。";
    error = true;
  }
  $("notice").hidden = !text;
  $("notice").classList.toggle("error", error);
  $("copy-draft").hidden = $("reload").hidden = !conflict;
  $("close-notice").hidden = conflict;
  $("message").textContent = text;
}
function fail(e) {
  if (e.conflict) {
    conflict = true;
    clearTimeout(autoTimer);
    statusLine();
  }
  notify(e.message, true);
}
function panel(show) {
  document.body.classList.toggle("library", show);
  $("panel").setAttribute("aria-expanded", show);
}
function layout(next) {
  if (narrow.matches && next === "split") next = "edit";
  document.body.dataset.mode = next;
  for (const button of document.querySelectorAll("[data-view]")) button.setAttribute("aria-pressed", button.dataset.view === next);
  if (next !== "edit" && file) schedule(0);
}
$("panel").onclick = () => panel(!document.body.classList.contains("library"));
$("shade").onclick = () => panel(false);
$("close-notice").onclick = () => notify("");
drawer.onchange = () => panel(!drawer.matches);
narrow.onchange = () => layout(narrow.matches ? "edit" : "split");
for (const button of document.querySelectorAll("[data-view]")) button.onclick = () => layout(button.dataset.view);
panel(!drawer.matches);
layout("split");

$("focus").onclick = () => {
  const enter = !focusLayout;
  document.body.classList.toggle("focused", enter);
  $("focus").setAttribute("aria-pressed", enter);
  $("focus").title = enter ? "退出专注 (Esc)" : "专注写作 (Esc 退出)";
  if (enter) {
    focusLayout = mode();
    layout("edit");
  } else {
    layout(focusLayout);
    focusLayout = null;
  }
  editor.focus({ preventScroll: true });
};
function library() {
  const nav = $("files"),
    query = $("search").value.trim().toLowerCase();
  nav.replaceChildren();
  const matches = posts.filter((p) => (p.title + " " + p.path).toLowerCase().includes(query));
  for (const [name, icon, items] of [
    ["草稿", "edit", matches.filter(draft)],
    ["文章", "book", matches.filter((p) => !draft(p))],
    ["试写", "pen", query ? [] : [{ title: "从一段笔记开始" }]],
  ]) {
    if (query && !items.length) continue;
    const heading = el("h3");
    heading.innerHTML = '<svg aria-hidden="true"><use href="/icons.svg#' + icon + '"/></svg>' + name;
    heading.append(el("span", name === "试写" ? "示例" : items.length));
    nav.append(heading);
    for (const p of items) {
      const row = el("button");
      row.innerHTML = '<svg aria-hidden="true"><use href="/icons.svg#doc"/></svg>';
      const label = el("span", p.title);
      row.append(label);
      row.title = p.path || "示例不写入文件";
      row.setAttribute("aria-current", file?.path === p.path);
      if (p.path) label.append(el("small", p.path.split("/").pop().slice(0, 10)));
      row.onclick = async () => {
        if (file && p.path === file.path) {
          if (drawer.matches) panel(false);
          return;
        }
        if (await canLeave()) load(p.path).catch(fail);
      };
      nav.append(row);
    }
  }
  if (query && !matches.length) nav.append(el("p", "没有找到文稿"));
}
$("search").oninput = library;
async function canLeave() {
  if (saving || reading) return false;
  if (auto && dirty && !conflict) {
    await save("auto");
    return !dirty;
  }
  return !dirty || confirm("当前有未保存的内容。放弃这些改动吗？");
}
async function refresh(watch = false) {
  const original = file;
  const listing = await api("list");
  if (original !== file) return;
  today = listing.today;
  if (JSON.stringify(posts) !== JSON.stringify(listing.posts)) {
    posts = listing.posts;
    library();
  }
  if (!watch) return listing.selected;
  if (!file?.path || saving || reading || modalOpen() || document.body.inert) return;
  const disk = posts.find((p) => p.path === file.path);
  if (disk?.revision === file.revision || conflict) return;
  if (dirty || !disk) fail({ conflict: true });
  else await load(file.path, true);
}

function getSource() {
  const nl = file.source.includes("\r\n") ? "\r\n" : "\n";
  const [opening, closing] = delimiters;
  return (opening + yaml.value + closing + (editor.value && !closing.endsWith("\n") ? "\n" : "") + editor.value).replaceAll("\n", nl);
}
function syncTitle(fallback = "") {
  const value = yaml.value.match(/^title:[ \t]*(.*)$/m)?.[1]?.trim();
  let plain;
  if (value?.startsWith('"')) {
    try {
      plain = JSON.parse(value);
    } catch {
      /* Complex YAML stays in the properties editor. */
    }
  } else if (value && !/^[>|!&*[{]|\s#/.test(value)) {
    plain = value.startsWith("'") ? value.slice(1, -1).replaceAll("''", "'") : value;
  }
  title.readOnly = typeof plain !== "string";
  title.value = plain ?? fallback;
  title.title = title.readOnly ? "请在属性中修改复杂的 YAML 标题" : "修改标题会保留文件名与原网址";
}

function show(p, external = false) {
  // Keep a single blank separator after the front matter out of the editable body.
  const split = p.source.replaceAll("\r\n", "\n").match(/^(---[ \t]*\n)([\s\S]*?)(\n---[ \t]*(?:\n\n?|$))([\s\S]*)$/);
  if (!split) throw new Error("文件缺少标准 YAML 头，请先用文本编辑器检查。");
  clearTimeout(autoTimer);
  if (file?.path !== p.path) {
    auto = !!draft(p);
    previewOrigin = "";
    position = 0;
    preview.removeAttribute("src");
    $("open").removeAttribute("href");
    $("blog").removeAttribute("href");
  }
  file = p;
  dirty = conflict = lastAuto = composing = false;
  delimiters = [split[1], split[3]];
  yaml.value = split[2];
  editor.value = split[4];
  syncTitle(p.title);
  if (!external) {
    editor.scrollTop = 0;
    editor.setSelectionRange(0, 0);
    $("fields").hidden = true;
    $("settings").setAttribute("aria-expanded", false);
    if (drawer.matches) panel(false);
    if (mode() === "preview" && narrow.matches) layout("edit");
  }
  $("kind").textContent = !p.path ? "试写示例" : draft(p) ? "本地草稿" : "文章";
  $("date").textContent = p.path ? p.path.split("/").pop().slice(0, 10) : "Markdown";
  $("date").title = p.path || "";
  $("ready").hidden = !draft(p);
  $("autosave").hidden = !file.path;
  $("history").hidden = !file.path;
  sessionStorage.setItem("desk-file", p.path || "");
  notify(external ? "已载入磁盘上的新版本。" : "");
  library();
  statusLine();
  schedule(0);
}
async function load(path, external = false) {
  if (reading) return;
  reading = true;
  const original = file;
  const previous = original && getSource();
  try {
    const p = await api("read", { path });
    if (file !== original || (file && getSource() !== previous) || modalOpen() || saving) return;
    if (external && (file.path !== path || dirty || document.body.inert)) return;
    show(p, external);
  } finally {
    reading = false;
  }
}
$("reload").onclick = () => {
  if (!dirty || confirm("将放弃编辑区里尚未保存的改动，重新读取磁盘文件。继续吗？")) load(file.path).catch(fail);
};
function statusLine() {
  const value = editor.value;
  const chars = Array.from(value.replace(/\s/g, "")).length;
  const words = value.match(/[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]|[\p{Script=Latin}\d]+/gu)?.length || 0;
  $("count").textContent = chars.toLocaleString() + " 字符";
  $("duration").textContent = words ? "约 " + Math.ceil(words / 300) + " 分钟读完" : "";
  const saved = lastAuto ? "已自动保存到本机" : "已保存到本机";
  const idle = file.path ? saved : "示例仅供试写";
  $("status").textContent = conflict ? "保存已暂停" : saving ? "正在保存…" : dirty ? "未保存" : idle;
  $("focus-status").textContent = $("status").textContent;
  $("status").title = file.path || "";
  $("status").classList.toggle("changed", dirty || conflict);
  $("autosave").setAttribute("aria-checked", auto);
  $("autosave").disabled = conflict;
  $("history").disabled = saving;
  $("save").disabled = saving || (file.path && !dirty && !conflict);
  $("save").textContent = conflict ? "另存副本" : file.path ? "保存" : "另存草稿";
  $("ready").disabled = saving || dirty || conflict;
}
function queueSave() {
  clearTimeout(autoTimer);
  if (file.path && auto && dirty && !saving && !conflict && !composing) autoTimer = setTimeout(() => save("auto"), 1500);
}
$("autosave").onclick = () => {
  auto = !auto;
  statusLine();
  queueSave();
};
function edit() {
  if (!file) return;
  if (!conflict) notify("");
  dirty = getSource() !== file.source;
  statusLine();
  queueSave();
  if (!composing) schedule();
}
for (const field of [editor, yaml, title]) {
  field.addEventListener("compositionstart", () => {
    composing = true;
    clearTimeout(autoTimer);
    clearTimeout(timer);
    latest++;
  });
  field.addEventListener("compositionend", () => {
    composing = false;
    edit();
  });
}
title.oninput = () => {
  yaml.value = yaml.value.replace(/^title:.*$/m, () => "title: " + JSON.stringify(title.value));
  edit();
};
yaml.oninput = () => {
  syncTitle();
  edit();
};
editor.oninput = edit;
$("settings").onclick = () => {
  const open = $("fields").hidden;
  $("fields").hidden = !open;
  $("settings").setAttribute("aria-expanded", open);
  if (open) yaml.focus();
};

const preview = $("preview");
let previewOrigin = "",
  position = 0;
function scrollPreview() {
  if (previewOrigin) preview.contentWindow.postMessage({ previewPosition: position }, previewOrigin);
}
preview.onload = scrollPreview;
window.addEventListener("message", (event) => {
  if (event.source !== preview.contentWindow || event.origin !== previewOrigin) return;
  const ratio = event.data?.previewPosition;
  if (Number.isFinite(ratio)) position = Math.max(0, Math.min(1, ratio));
});
editor.addEventListener(
  "scroll",
  () => {
    const range = editor.scrollHeight - editor.clientHeight;
    if (range <= 0 || mode() !== "split" || focusLayout) return;
    position = Math.max(0, Math.min(1, editor.scrollTop / range));
    scrollPreview();
  },
  { passive: true }
);

function schedule(delay = 780) {
  clearTimeout(timer);
  const id = ++latest;
  if (mode() === "edit" || (focusLayout && document.body.classList.contains("focused"))) return;
  $("state").textContent = "正在排版…";
  $("state").toggleAttribute("data-busy", true);
  timer = setTimeout(() => render(id), delay);
}
async function render(id, check = false) {
  if (!file) return;
  busy = true;
  try {
    const result = await api(check ? "check" : "preview", { path: file.path, source: getSource() });
    if (id !== latest) return;
    previewOrigin = new URL(result.url).origin;
    preview.src = result.url;
    $("open").href = result.url;
    $("blog").href = result.blog;
    $("state").textContent = "Jekyll 预览";
    if (check) notify("检查通过 · 已验证当前内容、站内链接、归档和订阅源。" + (dirty ? " 改动尚未保存。" : ""));
  } catch (e) {
    if (id !== latest) return;
    $("state").textContent = "未更新";
    $("open").removeAttribute("href");
    $("blog").removeAttribute("href");
    fail(e);
  } finally {
    if (id === latest) $("state").toggleAttribute("data-busy", false);
    busy = false;
  }
}
$("check").onclick = async () => {
  clearTimeout(timer);
  $("check").disabled = true;
  notify("正在临时构建并检查当前内容…");
  await render(++latest, true);
  $("check").disabled = false;
};

// Give the extension a stable, top-level document instead of the live editor.
// Only the user opens the page. No SDK, translation request or Markdown write.
const translation = $("translation");
const articleLink = $("open-translation");
const copyLink = $("copy-translation");
const translationStatus = $("translation-status");
$("close-translation").onclick = () => translation.close();
$("translate").onclick = async () => {
  if (!file) return;
  articleLink.removeAttribute("href");
  copyLink.disabled = $("translate").disabled = true;
  translationStatus.textContent = "正在生成本地正文页…";
  translation.showModal();
  try {
    const result = await api("translation", { path: file.path, source: getSource() });
    articleLink.href = result.url;
    copyLink.disabled = false;
    translationStatus.textContent = "链接最多有效 15 分钟，仅在本机使用，请勿分享。";
  } catch (e) {
    translationStatus.textContent = e.message;
  } finally {
    $("translate").disabled = false;
  }
};
copyLink.onclick = async () => {
  try {
    await navigator.clipboard.writeText(articleLink.href);
    translationStatus.textContent = "链接已复制，请粘贴到 Chrome 地址栏。";
  } catch {
    translationStatus.textContent = articleLink.href;
  }
};

let importedSource;
async function create(copy, imported) {
  if (!file || saving || (!copy && !(await canLeave()))) return;
  importedSource = imported?.source;
  copying = copy;
  $("form").reset();
  $("form-error").textContent = "";
  $("new-date").value = today;
  $("heading").textContent = imported ? "导入本地草稿" : copy ? "另存为草稿" : "新建草稿";
  if (imported) {
    $("new-title").value = imported.name;
    $("slug").value = imported.slug || "";
    if (imported.date) $("new-date").value = imported.date;
  }
  if (copy) {
    $("new-title").value = title.value + (file.path ? " 副本" : "");
  }
  $("dialog").showModal();
}
$("cancel").onclick = () => $("dialog").close();
$("create").onclick = $("new").onclick = () => create(false);
$("import").onclick = () => $("markdown-file").click();
$("markdown-file").onchange = async (event) => {
  const input = event.target.files[0];
  if (!input) return;
  event.target.value = "";
  try {
    if (input.size > 5 * 1024 * 1024 || !/\.(md|markdown|txt)$/i.test(input.name)) throw new Error("请选择 5 MB 以内的 Markdown 或文本文件。");
    const text = new TextDecoder("utf-8", { fatal: true }).decode(await input.arrayBuffer()).replaceAll("\r\n", "\n");
    const [, date, slug] = input.name.match(/^(\d{4}-\d{2}-\d{2})-(.+)\.[^.]+$/) || [];
    let name = slug || input.name.replace(/\.[^.]+$/, "");
    let source = text;
    if (/^---[ \t]*\n/.test(text)) {
      const yaml = text.match(/^---[ \t]*\n([\s\S]*?)\n---[ \t]*(?:\n|$)/)?.[1];
      const raw = yaml?.match(/^title:[ \t]*(.+)$/m)?.[1].trim();
      if (!raw || /^[>|&*![]/.test(raw)) throw new Error("请在 Markdown 的 YAML 中填写单行 title 和 layout。");
      name = raw.startsWith('"') ? JSON.parse(raw) : raw.replace(/^'(.*)'$/, "$1").replaceAll("''", "'");
    } else {
      const heading = text.match(/^# (.+)\n/);
      if (heading) name = heading[1].trim();
      source = '---\nlayout: post\ntitle: ""\n---\n\n' + text.slice(heading?.[0].length || 0);
    }
    await create(false, { source, name, slug, date });
  } catch (e) {
    fail(e);
  }
};
$("form").onsubmit = async (e) => {
  e.preventDefault();
  $("dialog").inert = $("submit").disabled = true;
  try {
    const name = $("new-title").value.trim();
    const source = (copying ? getSource() : importedSource)?.replace(/^title:.*$/m, () => "title: " + JSON.stringify(name));
    const p = await api("new", { title: name, slug: $("slug").value.trim() || undefined, date: $("new-date").value, source });
    $("dialog").close();
    show(p);
    $("search").value = "";
    await refresh();
    editor.focus();
  } catch (e) {
    if ($("dialog").open) $("form-error").textContent = e.message;
    else fail(e);
  } finally {
    $("dialog").inert = $("submit").disabled = false;
  }
};

$("copy-draft").onclick = () => create(true);
async function save(mode = "manual") {
  if (!file || saving || composing) return;
  clearTimeout(autoTimer);
  if (!file.path || conflict) {
    if (mode === "manual") create(true);
    return;
  }
  if (!dirty) return;
  saving = true;
  statusLine();
  let written = false;
  try {
    const saved = await api("save", { path: file.path, revision: file.revision, source: getSource(), mode });
    // Never write the response into the textarea. Input can continue during a save.
    file = saved;
    written = true;
    lastAuto = mode === "auto";
    document.title = file.title + " · 写作台";
  } catch (e) {
    fail(e);
  } finally {
    dirty = file.source !== getSource();
    saving = false;
    statusLine();
    if (written) {
      queueSave();
      refresh().catch(fail);
    }
  }
}
$("save").onclick = () => save();
$("ready").onclick = async () => {
  if (!draft(file) || dirty || !confirm("检查后将草稿移入本地 _posts 目录。下次部署会包含这篇文章。本次不会提交或部署。继续吗？")) return;
  document.body.inert = true;
  notify("正在检查文章…");
  try {
    const p = await api("ready", { path: file.path, revision: file.revision });
    show(p);
    await refresh();
    notify("检查通过 · 已移入本地文章，尚未部署。");
  } catch (e) {
    fail(e);
  } finally {
    document.body.inert = false;
  }
};

for (const button of document.querySelectorAll("[data-close]")) button.onclick = () => $(button.dataset.close).close();
for (const dialog of document.querySelectorAll("dialog")) {
  dialog.addEventListener("click", (e) => {
    if (e.target !== dialog || dialog.inert) return;
    const box = dialog.getBoundingClientRect();
    if (e.clientX < box.left || e.clientX > box.right || e.clientY < box.top || e.clientY > box.bottom) dialog.close();
  });
  dialog.addEventListener("cancel", (e) => {
    if (dialog.inert) e.preventDefault();
  });
}

const versions = $("versions"),
  snapshots = $("snapshots"),
  versionText = $("version-source");
const compare = $("compare"),
  restore = $("restore"),
  historyMessage = $("history-message");
let selected, snapshot;
function displaySnapshot(current) {
  const source = current ? getSource() : snapshot.source;
  const other = current ? snapshot.source : getSource();
  // Highlight the changed range between the common first and last lines.
  const lines = source.split("\n"),
    original = other.split("\n");
  let start = 0,
    tail = 0;
  while (start < lines.length && lines[start] === original[start]) start++;
  while (tail < Math.min(lines.length, original.length) - start && lines.at(-1 - tail) === original.at(-1 - tail)) tail++;
  const mark = el("mark", lines.slice(start, lines.length - tail).join("\n"));
  mark.classList.toggle("current", current);
  versionText.replaceChildren(
    lines.slice(0, start).join("\n") + (start && start < lines.length ? "\n" : ""),
    mark,
    (tail && start < lines.length - tail ? "\n" : "") + lines.slice(lines.length - tail).join("\n")
  );
  versionText.scrollTop = Math.max(0, mark.offsetTop - versionText.clientHeight / 3);
  $("version-title").textContent = current ? "当前稿 · " + title.value : snapshot.title;
  compare.textContent = current ? "回到历史稿" : "查看当前稿";
  compare.setAttribute("aria-pressed", current);
  restore.disabled = current || dirty || conflict || snapshot.id === file.revision;
}
compare.onclick = () => displaySnapshot(compare.getAttribute("aria-pressed") !== "true");
async function selectVersion(row, id) {
  selected?.setAttribute("aria-current", false);
  selected = row;
  selected.setAttribute("aria-current", true);
  compare.hidden = restore.disabled = true;
  versionText.textContent = "正在读取…";
  try {
    const result = await api("version", { path: file.path, id });
    if (selected !== row) return;
    snapshot = result;
    compare.hidden = false;
    displaySnapshot(false);
  } catch (e) {
    if (selected === row) versionText.textContent = e.message;
  }
}
$("history").onclick = async () => {
  if (!file.path || saving) return;
  snapshots.replaceChildren();
  selected = snapshot = null;
  compare.hidden = restore.disabled = true;
  $("version-title").textContent = "";
  versionText.textContent = "正在读取…";
  historyMessage.textContent = "";
  versions.showModal();
  if (auto && dirty && !conflict) await save("auto");
  if (!versions.open) return;
  try {
    const original = file;
    const data = await api("history", { path: file.path });
    if (!versions.open || file !== original) return;
    const records = data.versions.filter((v) => v.id !== file.revision);
    if (!records.length) {
      $("version-title").textContent = "暂无历史版本";
      versionText.textContent = "每次保存更改前，写作台都会在本机保留上一版。";
      return;
    }
    for (const entry of records) {
      const row = el("button");
      const time = new Date(entry.created_at);
      const stamp = time.toLocaleString("zh-CN", {
        month: "2-digit",
        day: "2-digit",
        hour: "2-digit",
        minute: "2-digit",
        second: "2-digit",
        hour12: false,
      });
      const reason = { auto: "自动保存前", manual: "手动保存前", restore: "恢复前" }[entry.reason];
      row.append(el("strong", stamp), el("small", reason + " · " + Math.ceil(entry.size / 102.4) / 10 + " KB"));
      row.title = entry.title + " · " + time.toLocaleString();
      row.onclick = () => selectVersion(row, entry.id);
      snapshots.append(row);
    }
    historyMessage.textContent = conflict
      ? "请先解决磁盘冲突。"
      : dirty
        ? "请先保存当前修改，再恢复历史版本。"
        : "仅保留最近 50 个不同版本。恢复前会保存当前稿。";
    snapshots.firstElementChild.click();
  } catch (e) {
    versionText.textContent = e.message;
  }
};
restore.onclick = async () => {
  if (!snapshot || dirty || conflict || !confirm("恢复所选版本？当前稿将保留在历史中，可以再次恢复。")) return;
  versions.inert = true;
  try {
    const post = await api("restore", { path: file.path, id: snapshot.id, revision: file.revision });
    versions.close();
    show(post);
    notify("已恢复。可在历史中找回恢复前的版本。");
    await refresh();
  } catch (e) {
    if (e.conflict) {
      versions.close();
      fail(e);
    } else historyMessage.textContent = e.message;
  } finally {
    versions.inert = false;
  }
};
const formats = {
  heading: ["## ", "", "小标题"],
  bold: ["**", "**", "粗体"],
  italic: ["*", "*", "斜体"],
  quote: ["> ", "", "引用"],
  list: ["- ", "", "列表项"],
  code: ["`", "`", "code"],
  link: ["[", "](https://)", "链接文字"],
  image: ["![", "](/assets/img/)", "图片说明"],

  subheading: ["### ", "", "小标题"],
  strike: ["~~", "~~", "删除线"],
  ordered: ["1. ", "", "列表项"],
  checklist: ["- [ ] ", "", "待办事项"],
  block: ["~~~\n", "\n~~~", "code"],
  table: ["| ", " | 标题 |\n| --- | --- |\n| 内容 | 内容 |", "标题"],
  math: ["$$\n", "\n$$", "x^2"],
  line: ["---\n\n", "", ""],
};
function insert(text, offset = text.length, length = 0) {
  const start = editor.selectionStart;
  editor.focus({ preventScroll: true });
  // Chrome's native editing command keeps toolbar edits in the browser's undo stack.
  if (!document.execCommand("insertText", false, text)) {
    editor.setRangeText(text);
    edit();
  }
  editor.setSelectionRange(start + offset, start + offset + length);
}
function format(kind) {
  if ($("formats").matches(":popover-open")) $("formats").hidePopover();
  const start = editor.selectionStart,
    end = editor.selectionEnd;
  let [before, after, placeholder] = formats[kind];
  let text = editor.value.slice(start, end) || placeholder;
  if (["list", "quote", "ordered", "checklist"].includes(kind)) {
    let number = 1;
    text = text.replace(/\n(?=.)/g, () => "\n" + (kind === "ordered" ? ++number + ". " : before));
  }
  if (!["bold", "italic", "strike", "code", "link", "image"].includes(kind)) {
    if (start && editor.value[start - 1] !== "\n") before = "\n" + before;
    if (editor.value[end] && editor.value[end] !== "\n") after += "\n";
  }
  insert(before + text + after, before.length, text.length);
}
for (const b of document.querySelectorAll("[data-format]")) b.onclick = () => format(b.dataset.format);

const picker = $("emoji-picker"),
  emojiSearch = $("emoji-search"),
  grid = $("emoji-grid");
const catalog = window.emojiCatalog;
const recent = [];
let group;
function showEmoji() {
  const query = emojiSearch.value.trim();
  grid.replaceChildren();
  function section(name, entries) {
    if (!entries.length) return;
    grid.append(el("h3", name));
    for (const item of entries) {
      const key = el("button", item.emoji);
      key.title = item.name;
      key.setAttribute("aria-label", item.name + " " + item.emoji);
      key.onclick = () => {
        const previous = recent.findIndex((v) => v.emoji === item.emoji);
        if (previous !== -1) recent.splice(previous, 1);
        recent.unshift(item);
        recent.length = Math.min(8, recent.length);
        picker.close();
        insert(item.emoji);
      };
      grid.append(key);
    }
  }
  if (query || group) section(query ? "搜索结果" : group, catalog.search(query, group));
  else {
    section("最近使用", recent);
    for (const category of catalog.groups) section(category.name, catalog.search("", category.name));
  }
  if (!grid.childElementCount) grid.append(el("h3", "没有匹配的表情"));
  for (const b of $("emoji-groups").children) b.setAttribute("aria-pressed", group === b.dataset.group);
  grid.scrollTop = 0;
}
for (const category of [{ name: "", icon: "全部" }, ...catalog.groups]) {
  const button = el("button", category.icon);
  button.title = category.name || "全部";
  button.setAttribute("aria-label", button.title);
  button.dataset.group = category.name;
  button.onclick = () => {
    group = category.name;
    emojiSearch.value = "";
    showEmoji();
  };
  $("emoji-groups").append(button);
}
$("emoji").onclick = () => {
  emojiSearch.value = group = "";
  showEmoji();
  picker.showModal();
};
emojiSearch.oninput = () => {
  group = "";
  showEmoji();
};
emojiSearch.onkeydown = (e) => {
  if (e.key === "Enter" && !e.isComposing) grid.querySelector("button")?.click();
};
let size = 16;
function typography(font, amount) {
  size += amount;
  if (font) editor.dataset.font = font;
  editor.style.fontSize = size + "px";
  $("size").textContent = size;
  $("smaller").disabled = size <= 13;
  $("larger").disabled = size >= 24;
  for (const b of document.querySelectorAll("button[data-font]")) b.setAttribute("aria-pressed", b.dataset.font === editor.dataset.font);
}
$("smaller").onclick = () => typography(null, -1);
$("larger").onclick = () => typography(null, 1);
for (const b of document.querySelectorAll("button[data-font]")) b.onclick = () => typography(b.dataset.font, 0);
typography("sans", 0);

window.addEventListener("keydown", (e) => {
  if (!file || e.isComposing || modalOpen() || document.querySelector(":popover-open")) return;
  if (e.key === "Escape") {
    if (focusLayout) $("focus").click();
    else if (drawer.matches) panel(false);
  }
  if (!(e.metaKey || e.ctrlKey)) return;
  const key = e.key.toLowerCase();
  if (key === "s") {
    e.preventDefault();
    save();
  }
  const action = { b: "bold", i: "italic", k: "link" }[key];
  if (e.target === editor && action) {
    e.preventDefault();
    format(action);
  }
});
window.addEventListener("beforeunload", (e) => {
  if (dirty || saving) {
    e.preventDefault();
    e.returnValue = "";
  }
});
async function init() {
  if (ticket) {
    session = (await api("session", { ticket })).session;
    ticket = null;
    sessionStorage.setItem("desk-session", session);
  } else {
    session = sessionStorage.getItem("desk-session");
  }
  if (!session) return;
  const selected = await refresh();
  const requested = requestedFile || sessionStorage.getItem("desk-file") || selected;
  document.body.classList.remove("locked");
  await load(requested && posts.some((p) => p.path === requested) ? requested : posts[0]?.path);
  const watch = setInterval(() => {
    if (!document.hidden && !busy) refresh(true).catch(fail);
  }, 2500);
  $("stop").onclick = async () => {
    if (auto && dirty && !conflict) await save("auto");
    if (dirty || saving || conflict) return notify("请先保留当前修改，再停止写作台。", true);
    if (!confirm("将停止本机写作台和预览服务。请确认其他标签页的修改都已保存。继续吗？")) return;
    document.body.inert = true;
    try {
      await api("stop", {});
      sessionStorage.removeItem("desk-session");
      sessionStorage.removeItem("desk-file");
      clearInterval(watch);
      $("stopped").showModal();
      $("stopped").inert = true;
    } catch (e) {
      document.body.inert = false;
      fail(e);
    }
  };
}
init().catch((e) => {
  if (document.body.classList.contains("locked")) $("lock-message").textContent = e.message;
  else fail(e);
});
