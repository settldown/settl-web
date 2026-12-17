import { inferRemoteSize } from "astro:assets";
import type { ImageMetadata } from "astro";
import placeholder from "../assets/placeholder.jpg";
import { cdnUrl } from "./cdn";

/** Widths Astro builds for every photo. 800 suits most phones. */
export const photoWidths = [400, 640, 800, 960, 1280, 1920];

/** AVIF files are smaller than WebP for the same look. */
export const photoFormat = "avif";

/** Sizes for a photo in one column of a two-column layout. */
export const splitSizes =
  "(min-width: 1280px) 640px, (min-width: 768px) 50vw, 100vw";

/** Sizes for the full-width banner photo. */
export const bannerSizes = "(min-width: 1280px) 1280px, 100vw";

const width = 1920;

/**
 * Picks the photo to show: a local file, a CloudFront file,
 * or the placeholder when neither exists yet.
 */
export async function resolvePhoto(localSrc?: ImageMetadata, file?: string) {
  const remoteSrc = localSrc ? undefined : cdnUrl(file);
  // Remote photos need a height too, so Astro can resize them.
  const remoteSize = remoteSrc ? await inferRemoteSize(remoteSrc) : undefined;
  const image =
    remoteSrc && remoteSize
      ? {
          src: remoteSrc,
          width,
          height: Math.round((width * remoteSize.height) / remoteSize.width),
        }
      : { src: localSrc ?? placeholder, width };
  return { image, isReal: Boolean(localSrc || remoteSize) };
}
