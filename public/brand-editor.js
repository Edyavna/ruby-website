(() => {
  "use strict";

  const select = document.querySelector("[data-brand-select]");
  const dialog = document.querySelector("[data-brand-editor]");
  const pageForm = document.querySelector("[data-brand-page-form]");
  if (pageForm) {
    let changed = false;
    pageForm.addEventListener("input", () => { changed = true; });
    pageForm.addEventListener("submit", () => { changed = false; });
    window.addEventListener("beforeunload", (event) => {
      if (!changed) return;
      event.preventDefault();
      event.returnValue = "";
    });
  }
  if (!select || !dialog) return;

  const trigger = document.querySelector("[data-open-brand-editor]");
  const preview = document.querySelector("[data-brand-preview-image]");
  const emptyPreview = document.querySelector("[data-brand-preview-empty]");
  const description = document.querySelector("[data-brand-description]");
  const pageLink = document.querySelector("[data-brand-page-link]");
  const status = document.querySelector("[data-brand-status]");
  const form = dialog.querySelector("[data-brand-editor-form]");
  const nameInput = form.elements.namedItem("brand[name]");
  const descriptionInput = form.elements.namedItem("brand[description]");
  const fileInput = form.elements.namedItem("brand[logo]");
  const removeInput = form.querySelector('input[type="checkbox"]');
  const uploadPreview = form.querySelector("[data-brand-upload-preview]");
  const uploadEmpty = form.querySelector("[data-brand-upload-empty]");
  const removeRow = form.querySelector("[data-brand-remove-row]");
  const deleteButton = form.querySelector("[data-brand-delete]");
  const newButton = form.querySelector("[data-brand-new]");
  const saveButton = form.querySelector('button[type="submit"]');
  const errors = form.querySelector("[data-brand-errors]");
  const unsaved = dialog.querySelector("[data-brand-unsaved]");
  let editingOption = null;
  let baseline = "";
  let busy = false;
  let pendingExit = null;
  let localPreviewUrl = null;
  let scrollPosition = 0;
  let previousOverflow = "";
  let editorScrollPosition = 0;
  const header = dialog.querySelector(".brand-editor-header");

  const fingerprint = () => JSON.stringify([
    nameInput.value, descriptionInput.value, removeInput.checked,
    Array.from(fileInput.files).map((file) => [file.name, file.size, file.lastModified])
  ]);
  const isDirty = () => fingerprint() !== baseline;
  const updateSelection = () => {
    const option = select.selectedOptions[0];
    const hasBrand = Boolean(option?.value);
    const logo = option?.dataset.logoUrl || "";
    preview.hidden = !logo;
    if (logo) preview.src = logo;
    else preview.removeAttribute("src");
    emptyPreview.hidden = Boolean(logo);
    emptyPreview.textContent = hasBrand ? "Логотип не загружен" : "Бренд не выбран";
    description.textContent = option?.dataset.description || "";
    description.hidden = !description.textContent;
    pageLink.hidden = !hasBrand;
    if (hasBrand) pageLink.href = option.dataset.editUrl;
    trigger.href = trigger.dataset.newUrl;
  };

  const updateUploadPreview = () => {
    if (localPreviewUrl) URL.revokeObjectURL(localPreviewUrl);
    localPreviewUrl = fileInput.files[0] ? URL.createObjectURL(fileInput.files[0]) : null;
    const url = localPreviewUrl || (!removeInput.checked && editingOption?.dataset.logoUrl);
    uploadPreview.hidden = !url;
    uploadEmpty.hidden = Boolean(url);
    if (url) uploadPreview.src = url;
    else uploadPreview.removeAttribute("src");
    removeRow.hidden = !editingOption?.dataset.logoUrl || Boolean(localPreviewUrl);
  };

  const startEditing = (option) => {
    editingOption = option?.value ? option : null;
    form.reset();
    form.inert = false;
    header.inert = false;
    unsaved.hidden = true;
    pendingExit = null;
    errors.hidden = true;
    nameInput.value = editingOption?.textContent || "";
    descriptionInput.value = editingOption?.dataset.description || "";
    dialog.querySelector("[data-brand-editor-title]").textContent = editingOption ? "Редактирование бренда" : "Новый бренд";
    deleteButton.hidden = !editingOption;
    newButton.hidden = !editingOption;
    updateUploadPreview();
    baseline = fingerprint();
    if (dialog.open) nameInput.focus({ preventScroll: true });
  };

  const close = () => {
    pendingExit = null;
    unsaved.hidden = true;
    form.inert = false;
    header.inert = false;
    dialog.close();
    document.documentElement.style.overflow = previousOverflow;
    window.scrollTo({ top: scrollPosition, behavior: "instant" });
    trigger.focus({ preventScroll: true });
    if (localPreviewUrl) URL.revokeObjectURL(localPreviewUrl);
    localPreviewUrl = null;
  };

  const requestLeave = (action = close) => {
    if (busy) return;
    if (!isDirty()) return action();
    pendingExit = action;
    editorScrollPosition = dialog.scrollTop;
    dialog.scrollTop = 0;
    form.inert = true;
    header.inert = true;
    unsaved.hidden = false;
    unsaved.focus({ preventScroll: true });
  };

  const showError = (messages) => {
    errors.textContent = messages.join(". ");
    errors.hidden = false;
    errors.tabIndex = -1;
    errors.focus({ preventScroll: true });
  };
  const request = async (url, method, body) => {
    const response = await fetch(url, {
      method, body, credentials: "same-origin",
      headers: { Accept: "application/json", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content }
    });
    if (!response.headers.get("Content-Type")?.includes("application/json")) {
      throw new Error("Не удалось сохранить бренд. Проверьте подключение и вход в админ-панель.");
    }
    const data = await response.json();
    if (!response.ok) throw new Error((data.errors || ["Не удалось сохранить бренд. Попробуйте ещё раз."]).join(". "));
    return data;
  };

  const save = async () => {
    if (busy) return;
    unsaved.hidden = true;
    form.inert = false;
    header.inert = false;
    if (!form.reportValidity()) {
      pendingExit = null;
      return;
    }
    const body = new FormData(form);
    body.set("return_product_id", select.dataset.returnProductId);
    if (select.dataset.returnQuery) body.set("q", select.dataset.returnQuery);
    const exit = pendingExit || close;
    busy = true;
    saveButton.textContent = "Сохраняем…";
    form.inert = true;
    form.setAttribute("aria-busy", "true");
    try {
      const data = await request(editingOption?.dataset.updateUrl || form.dataset.createUrl, editingOption ? "PATCH" : "POST", body);
      let option = Array.from(select.options).find((item) => item.value === String(data.id));
      if (!option) {
        option = new Option(data.name, data.id);
        select.add(option);
      }
      option.textContent = data.name;
      Object.assign(option.dataset, {
        logoUrl: data.logo_url, description: data.description, editUrl: data.edit_url,
        updateUrl: data.update_url, productsCount: String(data.products_count)
      });
      select.value = String(data.id);
      updateSelection();
      status.textContent = "Бренд сохранён. Чтобы привязать его к товару, сохраните товар.";
      baseline = fingerprint();
      exit();
    } catch (error) {
      pendingExit = null;
      form.inert = false;
      header.inert = false;
      dialog.scrollTop = editorScrollPosition;
      showError([error.message || "Проверьте подключение и попробуйте ещё раз."]);
    } finally {
      busy = false;
      saveButton.textContent = "Сохранить";
      form.inert = false;
      form.removeAttribute("aria-busy");
    }
  };

  select.addEventListener("change", updateSelection);
  trigger.addEventListener("click", (event) => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    startEditing(null);
    scrollPosition = window.scrollY;
    previousOverflow = document.documentElement.style.overflow;
    dialog.showModal();
    document.documentElement.style.overflow = "hidden";
    nameInput.focus({ preventScroll: true });
  });
  form.addEventListener("submit", (event) => {
    event.preventDefault();
    save();
  });
  fileInput.addEventListener("change", updateUploadPreview);
  removeInput.addEventListener("change", updateUploadPreview);
  dialog.querySelector("[data-brand-close]").addEventListener("click", () => requestLeave());
  dialog.addEventListener("cancel", (event) => {
    event.preventDefault();
    if (!unsaved.hidden) {
      unsaved.hidden = true;
      pendingExit = null;
      form.inert = false;
      header.inert = false;
      dialog.scrollTop = editorScrollPosition;
      nameInput.focus({ preventScroll: true });
    } else requestLeave();
  });
  dialog.addEventListener("click", (event) => {
    if (event.target !== dialog) return;
    const bounds = dialog.getBoundingClientRect();
    if (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom) requestLeave();
  });
  newButton.addEventListener("click", () => requestLeave(() => startEditing(null)));
  dialog.querySelector("[data-brand-save-exit]").addEventListener("click", save);
  dialog.querySelector("[data-brand-discard]").addEventListener("click", () => pendingExit?.());
  dialog.querySelector("[data-brand-continue]").addEventListener("click", () => {
    pendingExit = null;
    unsaved.hidden = true;
    form.inert = false;
    header.inert = false;
    dialog.scrollTop = editorScrollPosition;
    nameInput.focus({ preventScroll: true });
  });
  deleteButton.addEventListener("click", async () => {
    if (busy || !editingOption) return;
    const count = Number(editingOption.dataset.productsCount || 0);
    if (!window.confirm(`Удалить бренд «${editingOption.textContent}»?${count ? ` Товары (${count}) сохранятся без бренда.` : ""}`)) return;
    busy = true;
    form.inert = true;
    try {
      await request(editingOption.dataset.updateUrl, "DELETE");
      editingOption.remove();
      select.value = "";
      updateSelection();
      status.textContent = "Бренд удалён. Товары сохранены без бренда.";
      close();
    } catch (error) {
      form.inert = false;
      showError([error.message]);
    } finally {
      busy = false;
      form.inert = false;
    }
  });
  window.addEventListener("beforeunload", (event) => {
    if (!dialog.open || !isDirty()) return;
    event.preventDefault();
    event.returnValue = "";
  });
  updateSelection();
})();
