# syntax=docker/dockerfile:1.7

# ---------- Stage 1: build the static site ----------
FROM node:20-alpine AS builder
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

COPY . .

# The production env file is mounted only for this RUN step (BuildKit secret),
# so it never lands in an image layer or `docker history`.
# Astro/Vite reads .env.production automatically during `astro build`.
RUN --mount=type=secret,id=env,target=/app/.env.production \
    npm run build

# Safety net: refuse to ship a build that would tell Google not to index the
# site (happens when VERCEL_ENV=production is missing from the env file).
RUN if grep -q 'name="robots" content="noindex"' dist/index.html; then \
      echo "dist/index.html has noindex: is VERCEL_ENV=production in the env file?" >&2; \
      exit 1; \
    fi

# Stamp the build with its commit so deploy.sh can confirm which build the
# live site is actually serving (served at /version.txt).
ARG GIT_SHA=unknown
RUN echo "$GIT_SHA" > dist/version.txt

# ---------- Stage 2: serve dist/ ----------
# Unprivileged nginx: runs as a non-root user and listens on 8080.
FROM nginxinc/nginx-unprivileged:1.27-alpine AS runner

COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /app/dist /usr/share/nginx/html

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1