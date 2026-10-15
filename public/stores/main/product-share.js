(() => {
  "use strict";

  document.querySelectorAll("[data-share-product]").forEach((button) => {
    const panel = button.closest(".purchase-panel");
    const status = panel.querySelector("[data-share-status]");
    const link = panel.querySelector("[data-share-link]");
    button.hidden = false;
    button.addEventListener("click", async () => {
      if (button.disabled) return;
      const data = { title: button.dataset.shareTitle, url: button.dataset.shareUrl };
      status.textContent = "";
      link.hidden = true;
      button.disabled = true;
      try {
        if (typeof navigator.share === "function") {
          try {
            await navigator.share(data);
            return;
          } catch (error) {
            if (error.name === "AbortError") return;
          }
        }
        try {
          await navigator.clipboard.writeText(data.url);
          status.textContent = "Ссылка скопирована.";
        } catch {
          link.value = data.url;
          link.hidden = false;
          link.focus();
          link.select();
          status.textContent = "Скопируйте ссылку, чтобы поделиться товаром.";
        }
      } finally {
        button.disabled = false;
      }
    });
  });
})();
