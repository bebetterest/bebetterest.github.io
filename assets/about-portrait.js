/* Enhance the initial, server-rendered portrait and linked signature. */
(() => {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  const pronunciation = document.querySelector(".name-pronunciation");
  const audio = document.querySelector("#name-pronunciation-audio");
  if (audio && pronunciation) {
    const stop = () => pronunciation.classList.remove("is-playing");
    audio.addEventListener("playing", () => pronunciation.classList.add("is-playing"));
    for (const event of ["pause", "ended", "waiting", "error"]) audio.addEventListener(event, stop);
    pronunciation.addEventListener("click", () => {
      audio.currentTime = 0;
      audio.play().catch(stop);
    });
  }

  const profile = document.querySelector("[data-portrait-card]");
  if (!profile) return;
  const panels = [...profile.querySelectorAll(".portrait-panel")];
  if (!panels.length) return;
  const frame = profile.querySelector(".portrait-frame");
  const rail = profile.querySelector(".portrait-rail");
  const slider = profile.querySelector(".portrait-slider");
  const toggle = profile.querySelector(".portrait-toggle");
  const caption = profile.querySelector(".portrait-caption");
  const count = profile.querySelector(".portrait-count span");
  const expand = profile.querySelector(".portrait-expand");
  const embers = profile.querySelector(".portrait-embers");
  const spark = document.querySelector(".motto-spark");
  let selected = 0;
  let drag = null;

  // Only a completed change emits sparks. Subsequent changes replace the old burst.
  function lightSpark() {
    if (reduced.matches || !embers.animate) return;
    embers.replaceChildren();
    spark.getAnimations().forEach((a) => a.cancel());
    spark.animate([{ transform: "scale(1)" }, { transform: "scale(1.38)", color: "var(--ember)" }, { transform: "scale(1)" }], {
      duration: 420,
      easing: "ease-out",
    });
    const size = frame.clientWidth;
    const paths = [
      [0.09, -0.19],
      [0.2, -0.24],
      [0.31, -0.17],
      [0.23, -0.07],
      [0.13, -0.1],
      [0.32, 0.01],
      [0.15, 0.04],
      [0.25, 0.09],
    ];
    paths.forEach(([x, y], i) => {
      const pixel = document.createElement("i");
      pixel.className = "fa-solid fa-square";
      if (i % 3 === 1) pixel.style.color = "#efa73b";
      embers.append(pixel);
      const animation = pixel.animate(
        [
          { transform: "scale(.35)", opacity: 0 },
          { opacity: 1, offset: 0.18 },
          { transform: `translate(${x * size}px,${y * size}px) scale(.5)`, opacity: 0 },
        ],
        { duration: 360, delay: (i % 4) * 20, easing: "cubic-bezier(.2,.65,.4,1)", fill: "both" }
      );
      animation.onfinish = () => pixel.remove();
    });
  }

  function loadImage(index) {
    const img = panels[index]?.querySelector("img[data-src]");
    if (!img) return;
    img.src = img.dataset.src;
    img.removeAttribute("data-src");
  }
  function loadNeighbors() {
    [selected - 1, selected, selected + 1].forEach(loadImage);
  }
  function renderPosition() {
    const value = Number(toggle.value);
    const index = Math.round(value);
    [Math.floor(value), Math.ceil(value)].forEach(loadImage);
    rail.style.setProperty("--portrait-index", String(value));
    panels.forEach((panel, i) => {
      const distance = Math.min(1, Math.abs(i - value));
      panel.style.opacity = String(drag ? 1 - distance * 0.7 : i === index ? 1 : 0);
      panel.style.transform = drag && !reduced.matches ? `scale(${0.97 - distance * 0.06})` : "";
      panel.setAttribute("aria-hidden", String(i !== index));
    });
    slider.style.setProperty("--position", `${(value / Math.max(1, panels.length - 1)) * 100}%`);
    const { label, original } = panels[index].dataset;
    if (caption.textContent !== label) caption.textContent = label;
    count.textContent = String(index + 1).padStart(2, "0");
    toggle.setAttribute("aria-valuetext", label);
    expand.href = original;
  }
  function settle() {
    drag = null;
    frame.classList.remove("is-dragging");
    slider.classList.remove("is-dragging");
    const index = Math.round(Number(toggle.value));
    toggle.value = String(index);
    renderPosition();
    if (index !== selected) lightSpark();
    selected = index;
  }

  profile.addEventListener("pointerenter", loadNeighbors);
  toggle.addEventListener("focus", loadNeighbors);
  toggle.addEventListener("input", renderPosition);
  toggle.addEventListener("change", settle);
  toggle.addEventListener("keydown", (event) => {
    const moves = { ArrowRight: 1, ArrowUp: 1, ArrowLeft: -1, ArrowDown: -1 };
    if (!(event.key in moves) && event.key !== "Home" && event.key !== "End") return;
    event.preventDefault();
    toggle.value = String(event.key === "Home" ? 0 : event.key === "End" ? panels.length - 1 : selected + moves[event.key]);
    settle();
    loadNeighbors();
  });
  // Dragging the actual image and operating the native range share a single value.
  for (const target of [frame, toggle]) {
    target.addEventListener("pointerdown", (event) => {
      if (!event.isPrimary || event.button !== 0 || drag) return;
      drag = { id: event.pointerId, x: event.clientX };
      loadNeighbors();
      target.setPointerCapture(event.pointerId);
      slider.classList.add("is-dragging");
      frame.classList.add("is-dragging");
    });
    target.addEventListener("pointerup", settle);
    target.addEventListener("lostpointercapture", () => {
      if (drag) settle();
    });
    target.addEventListener("pointercancel", () => {
      toggle.value = String(selected);
      settle();
    });
  }
  frame.addEventListener("pointermove", (event) => {
    if (event.pointerId !== drag?.id) return;
    const offset = (drag.x - event.clientX) / frame.clientWidth;
    toggle.value = String(selected + Math.max(-1, Math.min(1, offset)));
    renderPosition();
  });
  toggle.addEventListener("blur", () => {
    if (!drag || !frame.hasPointerCapture(drag.id)) settle();
  });
})();
