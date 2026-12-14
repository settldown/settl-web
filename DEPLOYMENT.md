# Production deploys (Cloudflare Pages)

Flow: merge to `main` → GitHub Actions runs `astro check` and Prettier →
builds the site with the prod env file → checks for `noindex` → writes
`dist/version.txt` → uploads `dist/` to Cloudflare Pages → checks the new
deploy serves this commit's `version.txt`.

There is no server. Cloudflare serves the files, handles HTTPS, and turns
`/about.html` and `/about/` into `/about` on its own.

Staging stays on Vercel (`staging` branch). Team photos stay on our S3 bucket
behind CloudFront (`DISTRIBUTION_DOMAIN_NAME`).

## 1. Cloudflare (one time)

1. Create a free Cloudflare account.
2. Workers & Pages → Create → Pages → **Upload assets** (direct upload, not
   Git). Name the project (for example `settl`). Upload any folder once to
   create it; the production branch is `main`.
3. My Profile → API Tokens → Create token → Custom token:
   - Permission: Account → **Cloudflare Pages** → Edit.
   - Account resources: only our account.
4. Note the **Account ID** (shown on the Workers & Pages overview page).

## 2. GitHub (one time)

Settings → Environments → `production` (deployment branches: `main` only).

- Variables:
  - `CLOUDFLARE_ACCOUNT_ID`
  - `CLOUDFLARE_PAGES_PROJECT` (for example `settl`)
- Secrets:
  - `CLOUDFLARE_API_TOKEN`
  - `PROD_ENV_FILE`, the env file used for the production build:

    ```
    PUBLIC_FORM_ENDPOINT=https://script.google.com/macros/s/.../exec
    DISTRIBUTION_DOMAIN_NAME=abc123.cloudfront.net
    VERCEL_ENV=production
    ```

    `VERCEL_ENV=production` is required: without it every page gets
    `noindex` and the form's `returnTo` points at localhost. The deploy fails
    on purpose if it's missing.

## 3. First deploy and checks

Merge to `main`. The site appears at `https://<project>.pages.dev`. Check:

- Every page loads, and `/about.html` and `/about/` redirect to `/about`.
- The form sends a real message (row in the Sheet, email arrives).
- `https://<project>.pages.dev/version.txt` shows the commit SHA.
- View source on the home page: no `noindex`.
- The About page shows the team photos (if `DISTRIBUTION_DOMAIN_NAME` is
  wrong the build still passes but shows placeholders).

## 4. Domain cutover

1. Cloudflare → Add a site → `settlhere.com` (Free plan). Cloudflare scans the
   current DNS records.
2. **Compare every record with Squarespace's DNS list before going on.**
   Email records (MX, SPF/DKIM TXT, Google verification TXT) must all be
   there or email to business@settlhere.com stops.
3. Pages project → Custom domains → add `settlhere.com` and
   `www.settlhere.com`. Cloudflare will replace the old A records that point
   at EC2.
4. Squarespace → Domains → settlhere.com → DNS → Nameservers → use custom
   nameservers → the two Cloudflare gives you. The domain stays registered
   at Squarespace.
5. Wait for Cloudflare to show the site as Active (usually under an hour).
6. Check `curl https://settlhere.com/version.txt`, the form, and email.

## 5. Shut down AWS (after a week with no problems)

- Stop, then terminate, the EC2 instance. Release its Elastic IP.
- Delete the `settl` ECR repo and the `settl-github-deploy` and `settl-ec2`
  IAM roles.
- Remove the old GitHub `production` variables `AWS_REGION`,
  `AWS_DEPLOY_ROLE_ARN` and `EC2_INSTANCE_ID`.
- Keep the S3 bucket and CloudFront distribution that serve the photos.

## Rollback

Cloudflare → Workers & Pages → project → Deployments → pick an older
deploy → **Rollback to this deployment**. It's instant. Then fix `main`,
since the next merge deploys again.

## Security notes

- The Cloudflare token can only edit Pages in our account. Rotate it if it
  leaks.
- Anything in `PROD_ENV_FILE` that the site uses ends up in the built HTML/JS.
  Don't put real secrets in it.
