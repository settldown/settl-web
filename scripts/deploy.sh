#!/usr/bin/env bash
# Blue/green deploy for the settl static site on EC2.
#
#   sudo /opt/settl/deploy.sh <image-tag>        # deploy (tag = commit SHA)
#   sudo /opt/settl/deploy.sh "$(cat /var/lib/settl/previous_tag)"   # roll back
#
# Two container slots (ports 8081 / 8082). The new image starts in the idle
# slot, gets health-checked, then nginx's upstream is flipped to it and nginx
# is reloaded (graceful, zero downtime). Any failure before the flip leaves
# the live site untouched; a failure after the flip reverts the upstream.
set -euo pipefail

IMAGE_TAG="${1:-}"
if [[ ! "$IMAGE_TAG" =~ ^[A-Za-z0-9._-]{1,128}$ ]]; then
  echo "usage: $0 <image-tag>   (e.g. a commit SHA)" >&2
  exit 2
fi

CONFIG_FILE=/etc/settl/deploy.env
[[ -f "$CONFIG_FILE" ]] || { echo "missing $CONFIG_FILE" >&2; exit 2; }
# shellcheck source=/dev/null
source "$CONFIG_FILE"
: "${IMAGE_REPO:?IMAGE_REPO not set in $CONFIG_FILE}"
: "${AWS_REGION:?AWS_REGION not set in $CONFIG_FILE}"
VERIFY_HOST="${VERIFY_HOST:-}"   # optional, e.g. settlhere.com

APP=settl
PORT_A=8081
PORT_B=8082
UPSTREAM_FILE=/etc/nginx/settl-upstream.conf
STATE_DIR=/var/lib/settl
KEEP_IMAGES=3

log() { echo "[deploy $(date '+%H:%M:%S')] $*"; }
die() { echo "[deploy $(date '+%H:%M:%S')] ERROR: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run as root (sudo)"
command -v docker >/dev/null || die "docker not installed"
command -v aws >/dev/null || die "aws cli not installed"
docker info >/dev/null 2>&1 || die "docker daemon not running"

mkdir -p "$STATE_DIR"
exec 9>"$STATE_DIR/deploy.lock"
flock -n 9 || die "another deploy is already running"

IMAGE="$IMAGE_REPO:$IMAGE_TAG"

# ---- 1. Pull -------------------------------------------------------------
log "logging in to ECR (instance role)"
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "${IMAGE_REPO%%/*}" >/dev/null

log "pulling $IMAGE"
docker pull --quiet "$IMAGE" >/dev/null || die "could not pull $IMAGE"

# ---- 2. Pick the idle slot ----------------------------------------------
ACTIVE_PORT=""
if [[ -f "$UPSTREAM_FILE" ]]; then
  ACTIVE_PORT="$(grep -oE '127\.0\.0\.1:[0-9]+' "$UPSTREAM_FILE" | head -n1 | cut -d: -f2 || true)"
fi
if [[ "$ACTIVE_PORT" == "$PORT_A" ]]; then NEW_PORT=$PORT_B; else NEW_PORT=$PORT_A; fi
NEW_NAME="$APP-$NEW_PORT"
OLD_NAME=""
[[ -n "$ACTIVE_PORT" ]] && OLD_NAME="$APP-$ACTIVE_PORT"
log "live slot: ${ACTIVE_PORT:-none}; candidate: $NEW_NAME on 127.0.0.1:$NEW_PORT"

remove_candidate() {
  docker logs --tail 30 "$NEW_NAME" 2>&1 | sed 's/^/  | /' >&2 || true
  docker rm -f "$NEW_NAME" >/dev/null 2>&1 || true
}

# ---- 3. Start candidate + health check -----------------------------------
docker rm -f "$NEW_NAME" >/dev/null 2>&1 || true
docker run -d --name "$NEW_NAME" --restart unless-stopped \
  -p "127.0.0.1:$NEW_PORT:8080" \
  --label "settl.image-tag=$IMAGE_TAG" \
  "$IMAGE" >/dev/null

log "health-checking candidate"
healthy=false
for _ in $(seq 1 30); do
  if curl -fsS -o /dev/null --max-time 2 "http://127.0.0.1:$NEW_PORT/"; then
    healthy=true; break
  fi
  sleep 1
done
if ! $healthy; then
  remove_candidate
  die "candidate failed health check; live site untouched"
fi

# The build stamps its commit SHA into /version.txt. Images built before that
# change don't have it; for those we fall back to a plain 200 check.
EXPECT_VERSION="$(curl -fsS --max-time 2 "http://127.0.0.1:$NEW_PORT/version.txt" 2>/dev/null | tr -d '[:space:]' || true)"
if [[ -n "$EXPECT_VERSION" && "$EXPECT_VERSION" != "unknown" ]]; then
  if [[ "$EXPECT_VERSION" != "$IMAGE_TAG"* ]]; then
    remove_candidate
    die "candidate reports version $EXPECT_VERSION, expected $IMAGE_TAG; live site untouched"
  fi
  log "candidate is serving build $EXPECT_VERSION"
else
  EXPECT_VERSION=""
  log "WARNING: image has no version.txt; can't verify which build nginx serves"
fi

# ---- 4. Flip nginx upstream ---------------------------------------------
BACKUP="$(mktemp)"
HAD_UPSTREAM=false
if [[ -f "$UPSTREAM_FILE" ]]; then cp "$UPSTREAM_FILE" "$BACKUP"; HAD_UPSTREAM=true; fi
trap 'rm -f "$BACKUP"' EXIT

restore_upstream() {
  if $HAD_UPSTREAM; then cp "$BACKUP" "$UPSTREAM_FILE"; else rm -f "$UPSTREAM_FILE"; fi
}

log "pointing nginx at 127.0.0.1:$NEW_PORT"
printf 'server 127.0.0.1:%s;\n' "$NEW_PORT" > "$UPSTREAM_FILE"

if ! nginx -t 2>"$STATE_DIR/nginx-test.log"; then
  sed 's/^/  | /' "$STATE_DIR/nginx-test.log" >&2
  restore_upstream
  remove_candidate
  die "nginx -t failed; upstream reverted, live site untouched"
fi
systemctl reload nginx

# ---- 5. Verify the live site serves this build ---------------------------
if [[ -n "$VERIFY_HOST" ]]; then
  log "verifying https://$VERIFY_HOST/ via local nginx"
  ok=false
  live=""
  for _ in $(seq 1 10); do
    if curl -fsS -o /dev/null --max-time 5 \
         --resolve "$VERIFY_HOST:443:127.0.0.1" "https://$VERIFY_HOST/"; then
      if [[ -z "$EXPECT_VERSION" ]]; then ok=true; break; fi
      # A 200 alone isn't enough: nginx could still be serving something else
      # (e.g. an old root folder). Check it returns *this* build's version.
      live="$(curl -fsS --max-time 5 --resolve "$VERIFY_HOST:443:127.0.0.1" \
                "https://$VERIFY_HOST/version.txt" 2>/dev/null | tr -d '[:space:]' || true)"
      if [[ "$live" == "$EXPECT_VERSION" ]]; then ok=true; break; fi
    fi
    sleep 1
  done
  if ! $ok; then
    restore_upstream
    nginx -t && systemctl reload nginx
    remove_candidate
    if [[ -n "$EXPECT_VERSION" ]]; then
      die "https://$VERIFY_HOST/ serves version '${live:-none}', expected $EXPECT_VERSION. Is the host nginx config proxying to settl_app? Reverted to previous container"
    fi
    die "post-switch check failed; reverted to previous container"
  fi
  log "https://$VERIFY_HOST/ is serving $EXPECT_VERSION"
fi

# ---- 6. Record state, retire old slot, prune ----------------------------
[[ -f "$STATE_DIR/current_tag" ]] && cp "$STATE_DIR/current_tag" "$STATE_DIR/previous_tag"
echo "$IMAGE_TAG" > "$STATE_DIR/current_tag"

if [[ -n "$OLD_NAME" && "$OLD_NAME" != "$NEW_NAME" ]]; then
  sleep 5   # let nginx's old workers finish in-flight requests
  log "removing old container $OLD_NAME"
  docker rm -f "$OLD_NAME" >/dev/null 2>&1 || true
fi

log "pruning old images (keeping newest $KEEP_IMAGES)"
docker images "$IMAGE_REPO" --format '{{.Tag}}' \
  | grep -v '^<none>$' \
  | tail -n +$((KEEP_IMAGES + 1)) \
  | while read -r tag; do
      [[ "$tag" == "$IMAGE_TAG" ]] && continue
      docker rmi "$IMAGE_REPO:$tag" >/dev/null 2>&1 || true
    done
docker image prune -f >/dev/null

log "deployed $IMAGE_TAG (slot $NEW_PORT)"