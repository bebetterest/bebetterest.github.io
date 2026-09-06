/* Native disclosure buttons keep closed citations out of keyboard/AT navigation. */
(() => {
  document.querySelectorAll("[data-bib-toggle]").forEach((button) => {
    const panel = document.getElementById(button.getAttribute("aria-controls"));
    if (!panel) return;
    const sync = () => {
      const open = panel.classList.contains("open");
      if (!open && panel.contains(document.activeElement)) button.focus();
      panel.hidden = !open;
      panel.inert = !open;
      panel.setAttribute("aria-hidden", String(!open));
      button.setAttribute("aria-expanded", String(open));
    };
    button.addEventListener("click", () => {
      panel.classList.toggle("open");
      sync();
    });
    panel.addEventListener("keydown", (event) => {
      if (event.key !== "Escape") return;
      event.preventDefault();
      panel.classList.remove("open");
      sync();
      button.focus();
    });
    // Also synchronize if al-folio closes a citation when opening another panel.
    new MutationObserver(sync).observe(panel, { attributes: true, attributeFilter: ["class"] });
    sync();
  });
})();

// Preserve native radio selection and the three independent, printable results.
// Only interpolate values whose trait name still describes the same measure.
(() => {
  const form = document.querySelector(".mbti-form");
  if (!form) return;
  const activeTraits = () => {
    const choice = form.querySelector(".mbti-choice:checked");
    const panel = form.querySelector(".mbti-panel-" + choice.id.slice("mbti-".length));
    return new Map(
      [...panel.querySelectorAll(".mbti-traits li")].map((item) => [
        item.querySelector(".mbti-trait-label span").textContent,
        item.querySelector(".mbti-track span"),
      ])
    );
  };
  let last = activeTraits();
  form.addEventListener("change", () => {
    const current = activeTraits();
    if (!matchMedia("(prefers-reduced-motion: reduce)").matches) {
      current.forEach((track, name) => {
        const previous = last.get(name);
        if (!previous || !track.animate || previous.style.width === track.style.width) return;
        track.animate([{ width: previous.style.width }, { width: track.style.width }], { duration: 240, easing: "cubic-bezier(.22,1,.36,1)" });
      });
    }
    last = current;
  });
})();
