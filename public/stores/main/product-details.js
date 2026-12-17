(() => {
  "use strict";

  document.querySelectorAll("[data-product-info]").forEach((section) => {
    const list = section.querySelector("[data-product-info-tabs]");
    const tabs = [...list.querySelectorAll("a")];
    const panels = [...section.querySelectorAll("[data-product-info-panel]")];
    list.setAttribute("role", "tablist");
    const select = (index) => {
      tabs.forEach((tab, position) => {
        const active = position === index;
        tab.setAttribute("role", "tab");
        tab.setAttribute("aria-controls", panels[position].id);
        tab.setAttribute("aria-selected", String(active));
        tab.tabIndex = active ? 0 : -1;
        tab.classList.toggle("active", active);
        panels[position].setAttribute("role", "tabpanel");
        panels[position].tabIndex = 0;
        panels[position].hidden = !active;
      });
    };
    tabs.forEach((tab, index) => {
      tab.addEventListener("click", (event) => {
        if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
        event.preventDefault();
        select(index);
      });
      tab.addEventListener("keydown", (event) => {
        let next;
        if (event.key === "ArrowRight") next = (index + 1) % tabs.length;
        else if (event.key === "ArrowLeft") next = (index + tabs.length - 1) % tabs.length;
        else if (event.key === "Home") next = 0;
        else if (event.key === "End") next = tabs.length - 1;
        else return;
        event.preventDefault();
        select(next);
        tabs[next].focus({ preventScroll: true });
      });
    });
    const initial = panels.findIndex((panel) => `#${panel.id}` === location.hash);
    select(initial >= 0 ? initial : 0);
  });
})();

(() => {
  const list = document.getElementById("similar-list");
  if (!list) return;

  const controls = list.closest(".similar-products").querySelector(".similar-controls");
  const [previous, next] = controls.querySelectorAll("button");
  const update = () => {
    const remaining = list.scrollWidth - list.clientWidth - list.scrollLeft;
    controls.hidden = list.scrollWidth <= list.clientWidth + 1;
    previous.setAttribute("aria-disabled", String(list.scrollLeft <= 1));
    next.setAttribute("aria-disabled", String(remaining <= 1));
  };

  controls.addEventListener("click", (event) => {
    const button = event.target.closest("button");
    if (!button || button.getAttribute("aria-disabled") === "true") return;
    const [first, second] = list.children;
    const step = second.offsetLeft - first.offsetLeft;
    list.scrollBy({
      left: Number(button.dataset.direction) * step,
      behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth"
    });
  });
  list.addEventListener("scroll", update, { passive: true });
  new ResizeObserver(update).observe(list);
  update();
})();
