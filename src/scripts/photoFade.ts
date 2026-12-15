/** Marks a photo as loaded, so CSS fades it in. Errors count too, so the box never stays empty. */
function show(img: HTMLImageElement) {
  img.classList.add("is-loaded");
}

export function fadeInPhotos() {
  const photos = document.querySelectorAll<HTMLImageElement>(".photo-img");
  for (const img of photos) {
    if (img.complete) {
      show(img);
      continue;
    }
    img.addEventListener("load", () => show(img), { once: true });
    img.addEventListener("error", () => show(img), { once: true });
  }
}
