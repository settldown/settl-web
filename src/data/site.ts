import type { Link, SocialLink } from "./types";

const email = "business@settlhere.com";
const bookingUrl = "https://calendar.app.google/bDc757uya2mt2oex5";

export const site = {
  name: "Settl",
  url: "https://settlhere.com",
  tagline: "AI help for small businesses and nonprofits",
  description:
    "Settl is two software engineers in New York and Virginia helping small businesses and nonprofits save time with AI. We work in person across the East Coast and remotely anywhere.",
  email,
  emailHref: `mailto:${email}`,
  bookingUrl,
  formEndpoint: import.meta.env.PUBLIC_FORM_ENDPOINT ?? "",
  nav: [
    { label: "Services", href: "/services" },
    { label: "About", href: "/about" },
    { label: "Contact", href: "/contact" },
  ] satisfies Link[],
  // Same name as the button on pages with a contact section.
  navCta: { label: "Get in touch", href: "/contact" } satisfies Link,
  bookCall: {
    label: "Book a 30-minute call",
    href: bookingUrl,
    external: true,
  } satisfies Link,
  socials: [
    { label: "Settl on X", href: "https://x.com/settlhere", icon: "x" },
    {
      label: "Settl on Instagram",
      href: "https://www.instagram.com/settlhere/",
      icon: "instagram",
    },
  ] satisfies SocialLink[],
  skipLink: "Skip to content",
};
