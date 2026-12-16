type SaveDataNavigator = Navigator & { connection?: { saveData?: boolean } };

function whenIdle(run: () => void) {
  if ("requestIdleCallback" in window) requestIdleCallback(run);
  else setTimeout(run, 1);
}

/** Downloads each photo marked with data-photo-prefetch, so the next page shows it at once. */
function warm() {
  if ((navigator as SaveDataNavigator).connection?.saveData) return;
  const hints = document.querySelectorAll<HTMLTemplateElement>(
    "template[data-photo-prefetch]",
  );
  for (const hint of hints) {
    const img = new Image();
    // Same sizes and srcset as the real photo, so the browser picks the same file.
    img.sizes = hint.dataset.sizes ?? "";
    img.srcset = hint.dataset.srcset ?? "";
  }
}

/** Waits until this page has finished loading, so it never slows it down. */
export function prefetchPhotos() {
  if (document.readyState === "complete") whenIdle(warm);
  else addEventListener("load", () => whenIdle(warm), { once: true });
}
