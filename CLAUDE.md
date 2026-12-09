# CLAUDE.md — Settl website

## About the project

- Settl is two software engineers helping local small businesses save time with AI.
- The help is free while we get started. We volunteer with our first businesses to learn what they need.
- The site's job is to explain what we do and get owners to contact us or book a call.
- Contact email: business@settlhere.com
- Booking link (Calendly): https://calendly.com/business-settlhere/30min
- The domain is registered on Squarespace. The site is hosted elsewhere and the domain points to it with DNS records.
- Prod runs on our own AWS EC2 server (Docker + nginx). Staging runs on Vercel.

## Chat answer rules

- Answer my questions in bullet points only.
- Give the shortest answer that fully answers the question.
- Use simple English. No jargon unless I ask for it.
- Only explain more when I ask for more detail.
- These rules apply to chat answers, not to code, comments, or docs.

## File size rules

- No file may be longer than 400 lines. This includes tests.
- If a file is getting close to 400 lines, split it before adding more.
- Check line counts with `wc -l` after editing a file.
- This file (CLAUDE.md) follows the same limit.

## Reuse rules

- Make sure to reuse components wherever fits.
- Make sure to make common files for reusable components and css.
- Before writing a new component, check `src/components/` for one that already does the job.
- If the same markup appears twice, turn it into a component.
- If the same CSS value appears twice, turn it into a variable in `src/styles/tokens.css`.

## Tech stack

- Framework: Astro, static output only. Every page is built to plain HTML ahead of time.
- Styling: plain CSS. Global tokens and base styles in `src/styles/`, everything else in scoped `<style>` blocks inside components.
- Do not use Tailwind, Bootstrap, styled-components or any CSS-in-JS library.
- Language: TypeScript for data files, props and scripts.
- No React, Vue or other UI framework. Use Astro components and small vanilla `<script>` blocks.
- Fonts: Manrope (headings) and Nunito Sans (body), self-hosted with Fontsource. No Google Fonts requests.
- Sitemap: `@astrojs/sitemap`.
- Hosting: prod on AWS EC2 (Docker container behind nginx), staging on Vercel. Details in the Production deploys section.
- Form handling: Google Apps Script web app that saves each message to a Google Sheet and emails a copy. Details in the Forms section.
- Analytics: not decided yet. Do not add any tracking script until we choose one.
- Do not add a new dependency without asking first.

## Project structure

```
settl/
├── .github/workflows/
│   ├── check.yml          type check, Prettier and build on PRs and staging
│   └── deploy.yml         prod deploy on every merge to main
├── apps-script/          git-ignored local copy of the form handler (Code.gs)
├── deploy/
│   ├── deploy.env.example config for /etc/settl/deploy.env on the server
│   └── nginx/settl.conf   reference copy of the server's nginx site config
├── docker/
│   └── nginx.conf         nginx config baked into the image (clean URLs, caching)
├── public/
│   ├── favicon.svg
│   ├── settl-mark.svg
│   └── robots.txt
├── scripts/
│   └── deploy.sh          runs on the server; swaps in a new container
├── src/
│   ├── assets/            images Astro should optimize
│   ├── components/
│   │   ├── layout/        Nav, Footer, Container, Section
│   │   ├── ui/            Button, PhotoPlaceholder, CheckList
│   │   └── sections/      Hero, HelpGrid, FreeBanner, ContactSection, ServicesList
│   ├── data/
│   │   ├── site.ts        name, email, Calendly link, nav links
│   │   ├── audiences.ts   audience versions for /for/[audience]
│   │   ├── services.ts    the services checklist
│   │   └── team.ts        the two team members
│   ├── layouts/
│   │   └── BaseLayout.astro   <head>, SEO tags, JSON-LD, Nav, Footer
│   ├── pages/
│   │   ├── index.astro
│   │   ├── services.astro
│   │   ├── about.astro
│   │   ├── contact.astro
│   │   ├── thanks.astro
│   │   └── for/[audience].astro
│   ├── scripts/           small shared client scripts (for example the typing effect)
│   └── styles/
│       ├── tokens.css     colors, fonts, spacing, sizes
│       └── global.css     reset, base elements, .container, .button
├── .dockerignore
├── .env.example
├── CLAUDE.md              rules for working on the code
├── DEPLOYMENT.md          prod setup, cutover and rollback steps
├── DESIGN.md              page sections and copy
├── Dockerfile             builds the site and packs it into an nginx image
├── astro.config.mjs
├── package.json
└── tsconfig.json
```

- `src/pages/` only arranges sections. Pages should be short.
- All copy lives in `src/data/`. Components receive it through props. Do not hard-code copy inside components.
- One component per file. Each component does one job.
- Component files use PascalCase (`HelpGrid.astro`). Data and script files use camelCase (`audiences.ts`).

## Component rules

- Every component declares its props with `interface Props`.
- Give props sensible defaults so a component never breaks when a prop is missing.
- Build pages from shared pieces: `Section` for spacing and background, `Container` for max width, `Button` for every button and button-styled link.
- `Button` supports these variants: `primary` (dark green), `accent` (lime on dark), `outline`.
- Use `PhotoPlaceholder` until real photos exist. It takes a `label` describing the photo needed.
- Use `<a>` for navigation and `<button>` for actions. Never put click handlers on a `div` or `span`.

## CSS rules

- `tokens.css` holds every color, font, size and spacing value. Components use `var(--...)` only. No raw hex codes or font names in components.
- `global.css` holds only the reset, base element styles (body, headings, links, form fields) and shared classes (`.container`, `.button`, `.visually-hidden`).
- No inline `style` attributes.
- Layout with flexbox and grid plus `gap`. Prefer `flex-wrap` and `auto-fit` grids over media queries.
- Use `clamp()` for headings and section padding so they scale with screen size.
- Mobile first. Every page must work at 360px wide with no sideways scrolling.

### Design tokens

```css
:root {
  --color-lime: #e9ff6c;
  --color-lime-soft: #f4ffb8; /* form fields on lime */
  --color-beige: #e1d6c2; /* main background, footers */
  --color-cream: #f2f3e5; /* alternate sections, Services background */
  --color-ink: #1d2a20; /* text, buttons, dark bands */
  --color-muted: #4e4a3e; /* secondary text */
  --color-divider: #cfc8b3;
  --color-placeholder: #d6cbb5;
  --font-heading: "Manrope", "Helvetica Neue", Arial, sans-serif;
  --font-body: "Nunito Sans", "Helvetica Neue", Arial, sans-serif;
  --max-width: 1280px;
  --radius-pill: 999px;
  --radius-field: 10px;
  --tap-target: 44px;
}
```

## Content rules

- Never mention prices, fees or contracts. Our help is free for now.
- Never name a specific city, neighborhood or address on the site.
- Never invent clients, results, numbers or testimonials. We have no clients yet.
- Avoid lines that imply past clients, such as "most clients start with".
- Write for busy owners: short sentences, plain words, no tech jargon.
- Use curly apostrophes and quotes in site copy (’ “ ”). Keep straight quotes in code.
- Do not change approved copy without asking. If wording seems off, suggest the change.

## Pages

- Page content and layout live in `DESIGN.md`. Read it before building or changing any page.
- The design can change. When `DESIGN.md` and this file disagree about page content, `DESIGN.md` wins.
- Copy from `DESIGN.md` goes into `src/data/`, never straight into components.

## SEO rules

- Every page sets a unique `<title>` and meta description through `BaseLayout` props.
- One `<h1>` per page. Headings go in order (h1, h2, h3) with no skipped levels.
- Use semantic HTML: `header`, `nav`, `main`, `section`, `footer`, lists for lists.
- `BaseLayout` adds a canonical URL, Open Graph tags and LocalBusiness JSON-LD (name, email, URL, services).
- Set `site` in `astro.config.mjs` so the sitemap and canonical URLs are correct.
- `robots.txt` points to the sitemap.
- Every image has useful `alt` text, or `alt=""` if it is decoration.
- Use Astro's `<Image>` from `astro:assets` for photos in `src/assets/` so they are resized and compressed.
- Clean, readable URLs: `/services`, `/about`, `/for/restaurants`.

## Accessibility rules

- Every form field has a visible `<label>`.
- Text contrast at least 4.5:1. Check muted text on every background it sits on.
- Visible focus styles on links, buttons and fields. Never remove outlines without a replacement.
- Respect `prefers-reduced-motion` for every animation.
- Add a "Skip to content" link at the top of `BaseLayout`.
- Icon-only links get an `aria-label`. Decorative SVGs get `aria-hidden="true"`.

## Performance rules

- Ship zero JavaScript unless a feature needs it. Today only the typing headline and form feedback do.
- Client scripts are plain TypeScript in `<script>` tags or `src/scripts/`. No libraries.
- No third-party scripts. Analytics may be added later.
- Preload the heading font. Use `font-display: swap`.
- Keep each page light: aim for a Lighthouse score of 95 or more on mobile for performance, accessibility and SEO.

## Forms

- Forms post to a Google Apps Script web app. Its URL lives in `PUBLIC_FORM_ENDPOINT`.
- The script saves each message as a row in a Google Sheet (date, page, name, email, business, type, message) and emails a copy to business@settlhere.com.
- The Apps Script code is not in the repo. The Apps Script editor holds the live copy. A local copy at `apps-script/Code.gs` is git-ignored.
- Deploy it as a web app that anyone can access. After changing the form part, deploy a new version so the URL stays the same.
- With JavaScript: submit with `fetch`, show "Sending…" while waiting (Apps Script can take a few seconds), then an inline "Message sent" note or an error.
- Without JavaScript: the form still posts normally, and the script responds by sending the visitor to a `/thanks` page on our site.
- Show clear error messages next to the field that needs fixing.
- Add a hidden honeypot field. The script ignores any message where it is filled in.
- The script never loads on page view. It only runs when someone submits.

## Environment and secrets

- Keep secrets and endpoints in `.env`. Never commit `.env`.
- Keep `.env.example` up to date with every variable name and no real values.
- Build-time variables: `PUBLIC_FORM_ENDPOINT`, `DISTRIBUTION_DOMAIN_NAME`, `VERCEL_ENV`. All are optional, so local builds work without a `.env`.
- Staging gets these from the Vercel dashboard. Vercel sets `VERCEL_ENV` itself.
- Prod gets them from the `PROD_ENV_FILE` secret in the GitHub `production` environment. It must include `VERCEL_ENV=production`, or every page gets `noindex`.
- Values used by the site end up in the public HTML and JS. Never put real secret keys in them.
- Nothing secret lives on the EC2 server. Its old build `.env` is no longer used.

## Checks before finishing a task

- Run `wc -l` on every file you changed. Split any file near 400 lines.
- Run `npx astro check` and fix every error.
- Run `npm run build` and make sure it passes.
- Format with Prettier (with `prettier-plugin-astro`).
- Look for repeated markup or CSS you added, and move it into a shared component or token.
- If you add a test, it follows the 400-line limit like every other file.
- If you changed `Dockerfile`, `docker/nginx.conf` or `astro.config.mjs` build settings, test the image locally: `docker build --secret id=env,src=.env.production -t settl:local .`, then `docker run --rm -p 8080:8080 settl:local` and check a few pages.
- If you changed `scripts/deploy.sh`, run `bash -n scripts/deploy.sh` and remind me to copy it to the server.

## Environments

- Prod: the `main` branch, deployed by GitHub Actions to our EC2 server at settlhere.com. Public.
- Staging: the `staging` branch, deployed by Vercel to its branch URL. Behind Vercel login (Deployment Protection).
- Both use the same Apps Script form. Each message is tagged with the site it came from: staging emails start with "[Staging]".
- Staging and local builds add `noindex` so search engines skip them.

## Production deploys

- Every merge to `main` runs `.github/workflows/deploy.yml`:
  - Check: `astro check` and Prettier.
  - Build: builds the Docker image and pushes it to AWS ECR (repo `settl`, us-east-2), tagged with the commit SHA.
  - Deploy: tells the server, through AWS SSM (no SSH), to run `/opt/settl/deploy.sh <sha>`.
- `deploy.sh` starts the new container in the free slot (port 8081 or 8082), checks it, points nginx at it, then removes the old one. If any check fails, the live site keeps running.
- The image is the built site plus a small nginx. `docker/nginx.conf` serves it. Keep its rules in line with `build.format: "file"` and `trailingSlash: "never"` in `astro.config.mjs`.
- `/about.html` and `/about/` redirect to `/about`, the same as Vercel's clean URLs on staging.
- The build fails on purpose if `dist/index.html` has `noindex`.
- Each build writes its commit SHA to `/version.txt`. `deploy.sh` checks the live site serves that SHA. Check by hand with `curl https://settlhere.com/version.txt`.
- Rollback: Actions, "Deploy production", Run workflow, set `rollback_tag` to an older commit SHA. Or on the server: `sudo /opt/settl/deploy.sh "$(cat /var/lib/settl/previous_tag)"`.
- ECR tags are immutable. Re-running a workflow reuses the image already built for that commit.

### On the server

- The server needs only Docker, the AWS CLI, the SSM agent and nginx. No Node, no repo, no `.env`.
- `/opt/settl/deploy.sh` is a copy of `scripts/deploy.sh`. The workflow does not update it. After changing `scripts/deploy.sh`, copy it to the server again.
- `/etc/settl/deploy.env` holds `IMAGE_REPO`, `AWS_REGION` and `VERIFY_HOST`. Nothing secret.
- Host nginx (`/etc/nginx/conf.d/settl.conf`) handles HTTPS (Certbot) and forwards traffic to the container. `deploy.sh` only rewrites `/etc/nginx/settl-upstream.conf`. Never let a script rewrite `settl.conf`.
- If you edit `settl.conf` on the server, update `deploy/nginx/settl.conf` in the repo too.
- Container ports are bound to `127.0.0.1` only. Never publish them on `0.0.0.0`.
- `/var/www/settl` is the old pre-Docker build. Nothing writes to it anymore.

### AWS access

- GitHub signs in to AWS with OIDC. No AWS keys are stored in GitHub.
- Role `settl-github-deploy`: can push to the `settl` ECR repo and send SSM commands to our one instance.
- Its trust policy only accepts `repo:settldown@359101107/settl-web@1465287625:environment:production`. Our org's tokens include the org and repo IDs. If the repo is renamed, update the name part.
- Role `settl-ec2` is attached to the server. It lets the SSM agent receive commands and lets `deploy.sh` pull from ECR.
- GitHub `production` environment: restricted to `main`. Variables `AWS_REGION`, `AWS_DEPLOY_ROLE_ARN`, `EC2_INSTANCE_ID`. Secret `PROD_ENV_FILE`.
- Full setup steps are in `DEPLOYMENT.md`.

## Git

- Never commit straight to `main` or `staging`.
- Every feature or fix gets its own branch from `main` (for example `add-socials`).
- To test, open a PR from the feature branch to `staging`. Merge it once the check passes. Vercel deploys staging on every merge.
- Open a PR from the feature branch to `main` only after the change is approved on staging.
- Merge to `main` only through that PR. Prod updates when it merges: the deploy workflow runs automatically.
- GitHub enforces this on `main`: a PR, 1 approval from the other co-founder, and the "Type check and build" check must pass. Squash merge only.
- GitHub enforces this on `staging`: a PR and the "Type check and build" check. No approval needed.
- `main` and `staging` cannot be force-pushed or deleted.
- Feature branches are not deleted automatically, because each one has a PR to `staging` and then one to `main`. Delete the branch after its `main` PR merges.
- The check lives in `.github/workflows/check.yml`. It runs `astro check`, Prettier and the build.
- The prod deploy lives in `.github/workflows/deploy.yml`. Do not change its trigger, environment or AWS steps without asking.
- Small commits, one change each, with a clear message (for example "Add services checklist component").
- Do not commit build output (`dist/`), `node_modules/` or `.env`.

## Still open

- Real photos: home hero, services banner, about photo, two headshots, contact photo.
- Team names and bios.
- Analytics tool (discuss later).
- Rename the Calendly event to something like "Settl intro call".
- Decide whether to name a service area for local SEO (site copy currently names no location).
