"use strict";

// All writes go through the existing same-origin API. Publishing also requires
// a short-lived server plan and a second, explicit confirmation.
(() => {
  const dialog = $("publication"),
    bin = $("bin"),
    note = $("publish-note");
  const repo = "https://github.com/bebetterest/bebetterest.github.io";
  const labels = { publish: "发布", update: "更新", unpublish: "下架" };
  let plan,
    timer,
    latestRequest = 0;
  const current = () => ({ path: file.path, revision: file.revision });
  function stage(panel, heading) {
    $("publication-heading").textContent = heading;
    for (const name of ["pub-menu", "review", "delivery"]) $(name).hidden = name !== panel;
    note.textContent = "";
    note.classList.remove("error", "working");
    $("handoff-text").hidden = true;
    $("mirror").hidden = !file?.path;
    $("handoff").hidden = true;
    $("handoff").textContent = "复制镜像同步指令";
  }
  function problem(e) {
    note.classList.remove("working");
    note.classList.add("error");
    note.textContent = e.message;
    if (e.conflict) {
      dialog.close();
      fail(e);
    }
  }
  function syncCommand(sha) {
    // Only the validated Git commit goes into the agent prompt, never draft text.
    if (!/^[0-9a-f]{40}$/.test(sha)) return;
    $("handoff").hidden = false;
    $("handoff-text").value =
      "请核对 bebetterest/bebetterest.github.io 的 main 最新提交仍为 " +
      sha +
      "，检查该版本主站部署成功后，按 docs/SITES.md 将同一提交同步发布到现有的 Sites 公共镜像。只从该提交构建，不包含未提交的改动、工作台和其他草稿。核实两个站点的文章状态，若主分支已变化请先停止。";
  }
  $("handoff").onclick = async () => {
    try {
      await navigator.clipboard.writeText($("handoff-text").value);
      $("handoff").textContent = "已复制，发给 Codex 即可";
    } catch {
      $("handoff-text").hidden = false;
      $("handoff-text").select();
    }
  };

  async function menu() {
    const id = ++latestRequest;
    plan = null;
    stage("pub-menu", "发布与管理");
    $("pub-title").textContent = file.title;
    $("pub-path").textContent = file.path || "试写示例 · 还没有本地文件";
    for (const button of $("pub-menu").children) button.hidden = true;
    if (!dialog.open) dialog.showModal();
    if (!file.path) {
      $("sample-save").hidden = $("sample-new").hidden = $("sample-import").hidden = false;
      note.textContent = "打开文稿后，这里可以发布、更新、下架和删除。";
      return;
    }
    $("trash").hidden = !draft(file);
    $("plan-publish").hidden = !draft(file);
    $("publish-label").textContent = "发布到主站";
    note.textContent = "读取本地主分支…";
    try {
      const info = await api("publication", current());
      if (!dialog.open || id !== latestRequest) return;
      if (file.revision !== info.revision) throw Object.assign(new Error("请重新载入文件。"), { conflict: true });
      $("plan-publish").hidden = !info.changed;
      $("publish-label").textContent = info.tracked ? "更新主站文章" : "发布到主站";
      $("plan-remove").hidden = !info.tracked || draft(file);
      $("unready").hidden = info.tracked || draft(file);
      note.textContent = info.tracked ? (info.changed ? "本地有修改，更新时会保留原网址。" : "与本地 main 版本一致。") : "";
      if (info.tracked && !info.changed) syncCommand(info.base);
      if (info.receipt) {
        const previous = el("button", "查看上次推送 · " + info.receipt.sha.slice(0, 7));
        previous.onclick = () => delivery(info.receipt);
        note.append(previous);
      }
    } catch (e) {
      if (id === latestRequest) problem(e);
    }
  }
  $("manage").onclick = async () => {
    if (!file || reading || saving) return;
    if (file.path && auto && dirty && !conflict) await save("auto");
    if (file.path && (dirty || conflict)) return notify("请先保存当前修改，再管理发布。", true);
    await menu();
  };
  $("sample-save").onclick = () => {
    dialog.close();
    create(true);
  };
  $("sample-new").onclick = () => {
    dialog.close();
    create(false);
  };
  $("sample-import").onclick = () => {
    dialog.close();
    $("markdown-file").click();
  };
  dialog.addEventListener("close", () => {
    latestRequest++;
    clearTimeout(timer);
    plan = null;
    $("review-source").textContent = "";
  });

  async function prepare(operation) {
    const id = ++latestRequest;
    stage(null, "发布前检查");
    note.classList.add("working");
    note.textContent = "正在核对远端并构建主站与镜像，尚未推送…";
    try {
      const result = await api("prepare", { ...current(), operation });
      if (!dialog.open || id !== latestRequest) return;
      plan = result;
      const removing = plan.action === "unpublish";
      stage("review", "确认" + labels[plan.action]);
      $("pub-path").textContent = plan.target;
      $("review-description").textContent = removing
        ? "将从 GitHub 的 main 分支移除此文，触发主站重新部署。当前文件和历史会退回本地草稿。"
        : "仅将这篇文章提交到 GitHub 的 main 分支，触发主站部署。其他本地改动不会上传。";
      $("review-url").textContent = decodeURI("https://liyujian.cn" + plan.url);
      $("review-content").hidden = removing;
      $("review-content").open = false;
      $("review-source").textContent = removing ? "" : file.source;
      $("review-risk").textContent = removing
        ? "Git 历史和缓存中仍可能保留旧内容。镜像需要单独下架。"
        : "Markdown 原文和全部属性会公开。请确认没有私人信息、内部备注或密钥。";
      $("confirm-release").textContent = "确认" + labels[plan.action] + "到主站";
      if (removing) $("confirm-release").textContent = "确认从主站下架";
      $("confirm-release").disabled = false;
    } catch (e) {
      if (id !== latestRequest) return;
      stage("review", "暂时无法继续");
      $("review").hidden = true;
      problem(e);
    }
  }
  $("back-menu").onclick = menu;
  $("plan-publish").onclick = () => prepare("publish");
  $("plan-remove").onclick = () => prepare("unpublish");
  $("confirm-release").onclick = async () => {
    if (!plan) return;
    const token = plan.token;
    plan = null;
    dialog.inert = true;
    stage(null, "正在推送");
    note.classList.add("working");
    note.textContent = "正在复核文件并推送到 GitHub，请勿关闭页面。";
    try {
      const result = await api("release", { token });
      if (result.post) show(result.post);
      delivery(result);
      refresh().catch(fail);
    } catch (e) {
      stage(null, "未能确认推送");
      problem(e);
    } finally {
      dialog.inert = false;
    }
  };
  function delivery(result) {
    stage("delivery", "已推送至 GitHub");
    $("pub-path").textContent = "main · " + result.sha.slice(0, 8);
    $("push-notice").textContent = result.warning || "GitHub 已接收" + labels[result.action] + "提交。主站部署由 Actions 执行。";
    $("run-link").href = repo + "/actions/workflows/deploy.yml";
    $("post-link").href = "https://liyujian.cn" + (result.action === "unpublish" ? "/blog/" : result.url);
    syncCommand(result.sha);
    const end = Date.now() + 15 * 60 * 1000;
    const poll = async () => {
      clearTimeout(timer);
      $("check-run").disabled = true;
      $("run-state").textContent = "正在查询主站部署…";
      try {
        const { state, run } = await api("deployment", { sha: result.sha });
        if (!dialog.open || $("delivery").hidden) return;
        if (run) $("run-link").href = repo + "/actions/runs/" + run;
        const pending = ["queued", "in_progress", "waiting", "requested", "pending"].includes(state);
        $("run-state").textContent =
          state === "success" ? "主站部署工作流已成功。" : pending ? "主站部署排队或执行中…" : "部署未成功，请在 GitHub Actions 检查结果。";
        if (pending && Date.now() < end) timer = setTimeout(poll, 20000);
      } catch (e) {
        $("run-state").textContent = e.message;
      } finally {
        $("check-run").disabled = false;
      }
    };
    $("check-run").onclick = poll;
    poll();
  }

  async function move(action) {
    const deleting = action === "trash";
    if (!confirm(deleting ? "将这篇草稿和版本历史移入本机回收站？可以恢复。" : "将这篇待发布文章退回本地草稿？不会触发部署。")) return;
    dialog.inert = true;
    try {
      const result = await api(action, current());
      dialog.close();
      if (deleting) {
        await refresh();
        await load(posts[0]?.path);
        notify("已移入本机回收站，文稿和历史均可恢复。");
      } else {
        show(result);
        await refresh();
        notify("已退回本地草稿。");
      }
    } catch (e) {
      if (dialog.open) problem(e);
      else fail(e);
    } finally {
      dialog.inert = false;
    }
  }
  $("trash").onclick = () => move("trash");
  $("unready").onclick = () => move("unready");

  $("recycle").onclick = async () => {
    const list = $("deleted-list"),
      message = $("bin-message");
    list.replaceChildren();
    message.textContent = "正在读取…";
    bin.showModal();
    try {
      const { items } = await api("trash");
      message.textContent = items.length ? "" : "回收站是空的";
      for (const item of items) {
        const row = el("div"),
          label = el("div"),
          button = el("button", "恢复");
        label.append(el("strong", item.title), el("small", new Date(item.deleted_at).toLocaleString("zh-CN") + " 移入"));
        label.title = item.path;
        row.append(label, button);
        button.onclick = async () => {
          if (!(await canLeave())) return;
          bin.inert = true;
          try {
            const post = await api("recover", { id: item.id });
            bin.close();
            $("search").value = "";
            show(post);
            await refresh();
            notify("已恢复为本地草稿。");
          } catch (e) {
            message.textContent = e.message;
          } finally {
            bin.inert = false;
          }
        };
        list.append(row);
      }
    } catch (e) {
      message.textContent = e.message;
    }
  };
})();
