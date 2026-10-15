(() => {
  "use strict";
  const form = document.querySelector("[data-banner-editor]");
  if (!form) return;
  const container = form.querySelector("[data-banner-slides]");
  const template = form.querySelector("[data-banner-slide-template]");
  const add = form.querySelector("[data-add-banner-slide]");
  const message = form.querySelector("[data-banner-message]");
  const urls = new Map();
  const cards = () => [...container.querySelectorAll("[data-banner-slide]")].filter((card) => !card.hidden);
  const renumber = () => {
    const visible = cards();
    visible.forEach((card, index) => {
      card.querySelector("[data-banner-position]").value = index;
      card.querySelector("[data-banner-slide-title]").textContent = `Изображение ${index + 1}`;
      card.querySelector('[data-banner-move="up"]').disabled = index === 0;
      card.querySelector('[data-banner-move="down"]').disabled = index === visible.length - 1;
    });
    add.disabled = visible.length >= Number(container.dataset.maxSlides);
  };
  const initialize = (card) => {
    if (card.querySelector("[data-banner-destroy]").value === "1") {
      card.hidden = true;
      return;
    }
    const frame = card.querySelector("[data-banner-crop]");
    const image = card.querySelector("[data-banner-crop-image]");
    const file = card.querySelector("[data-banner-file]");
    const status = card.querySelector("[data-banner-file-status]");
    const fields = Object.fromEntries([...card.querySelectorAll("[data-banner-crop-field]")].map((field) => [field.dataset.bannerCropField, field]));
    const update = () => {
      frame.style.setProperty("--crop-x", `${Number(fields.x.value)}%`);
      frame.style.setProperty("--crop-y", `${Number(fields.y.value)}%`);
      frame.style.setProperty("--crop-zoom", fields.zoom.value);
    };
    const reset = () => { fields.x.value = 50; fields.y.value = 50; fields.zoom.value = 1; update(); };
    Object.values(fields).forEach((field) => field.addEventListener("input", update));
    const resetButton = card.querySelector("[data-reset-banner-crop]");
    resetButton.hidden = false;
    resetButton.addEventListener("click", reset);
    image.addEventListener("load", () => {
      file.setCustomValidity("");
      status.textContent = "Перетащите фото, чтобы выбрать видимый фрагмент.";
    });
    image.addEventListener("error", () => {
      status.textContent = "Не удалось открыть изображение. Выберите другой файл.";
      if (file.files.length) file.setCustomValidity(status.textContent);
    });
    file.addEventListener("change", () => {
      const selected = file.files[0];
      file.setCustomValidity("");
      if (!selected) return;
      if (!["image/jpeg", "image/png", "image/webp"].includes(selected.type) || selected.size > 10 * 1024 * 1024) {
        status.textContent = "Выберите JPG, PNG или WEBP размером до 10 МБ.";
        file.setCustomValidity(status.textContent);
        file.reportValidity();
        return;
      }
      if (urls.has(card)) URL.revokeObjectURL(urls.get(card));
      const url = URL.createObjectURL(selected);
      urls.set(card, url);
      image.src = url;
      image.hidden = false;
      reset();
      status.textContent = "Открываем изображение…";
    });
    let drag;
    frame.addEventListener("pointerdown", (event) => {
      if (event.button !== 0 || !image.naturalWidth || drag) return;
      frame.setPointerCapture(event.pointerId);
      drag = { id: event.pointerId, x: event.clientX, y: event.clientY };
      frame.classList.add("is-dragging");
    });
    frame.addEventListener("pointermove", (event) => {
      if (!drag || drag.id !== event.pointerId) return;
      const rect = frame.getBoundingClientRect();
      const scale = Math.max(rect.width / image.naturalWidth, rect.height / image.naturalHeight) * Number(fields.zoom.value);
      const move = (field, distance, overflow) => {
        if (overflow > 0.5) field.value = Math.max(0, Math.min(100, Number(field.value) - distance / overflow * 100));
      };
      move(fields.x, event.clientX - drag.x, image.naturalWidth * scale - rect.width);
      move(fields.y, event.clientY - drag.y, image.naturalHeight * scale - rect.height);
      drag.x = event.clientX;
      drag.y = event.clientY;
      update();
    });
    const stopDrag = () => { drag = null; frame.classList.remove("is-dragging"); };
    frame.addEventListener("pointerup", stopDrag);
    frame.addEventListener("pointercancel", stopDrag);
    frame.addEventListener("lostpointercapture", stopDrag);
    card.querySelectorAll("[data-banner-move]").forEach((button) => {
      button.hidden = false;
      button.addEventListener("click", () => {
        const visible = cards();
        const index = visible.indexOf(card);
        if (button.dataset.bannerMove === "up" && index > 0) container.insertBefore(card, visible[index - 1]);
        if (button.dataset.bannerMove === "down" && index < visible.length - 1) container.insertBefore(visible[index + 1], card);
        renumber();
        button.focus({ preventScroll: true });
      });
    });
    const remove = card.querySelector("[data-remove-banner-slide]");
    remove.hidden = false;
    remove.addEventListener("click", () => {
      if (urls.has(card)) { URL.revokeObjectURL(urls.get(card)); urls.delete(card); }
      card.querySelector("[data-banner-destroy]").value = "1";
      card.hidden = true;
      card.querySelectorAll("input").forEach((field) => {
        if (!field.name.endsWith("[id]") && !field.name.endsWith("[_destroy]")) field.disabled = true;
      });
      renumber();
      add.focus({ preventScroll: true });
    });
    update();
  };
  container.querySelectorAll("[data-banner-slide]").forEach(initialize);
  let next = Date.now();
  add.hidden = false;
  add.addEventListener("click", () => {
    if (cards().length >= Number(container.dataset.maxSlides)) return;
    const fragment = document.createElement("template");
    fragment.innerHTML = template.innerHTML.replaceAll("NEW_SLIDE", String(next++));
    const card = fragment.content.querySelector("[data-banner-slide]");
    container.append(card);
    initialize(card);
    renumber();
    card.querySelector("[data-banner-file]").focus();
    message.textContent = "Выберите фотографию для нового кадра.";
  });
  form.addEventListener("submit", (event) => {
    renumber();
    const empty = cards().find((card) => !card.querySelector('input[name$="[id]"]') && !card.querySelector("[data-banner-file]").files.length);
    // The initial empty card may stay empty when only banner text is being edited.
    if (empty && cards().length > 1) {
      event.preventDefault();
      message.textContent = "Выберите фото для каждой карточки или удалите пустую карточку.";
      empty.querySelector("[data-banner-file]").focus();
    }
  });
  form.querySelectorAll("[data-banner-text]").forEach((input) => {
    const preview = form.querySelector(`[data-banner-preview="${input.dataset.bannerText}"]`);
    input.addEventListener("input", () => { preview.textContent = input.value; });
  });
  renumber();
  window.addEventListener("pagehide", (event) => {
    if (event.persisted) return;
    urls.forEach((url) => URL.revokeObjectURL(url));
    urls.clear();
  });
})();
