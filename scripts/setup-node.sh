#!/usr/bin/env bash
# Prepares a node (Raspberry Pi 5 or desktop) for the SO-101 stack.
#
#   REPO_URL=https://github.com/<user>/<repo>.git CALIB_SRC=<laptop>:.cache/huggingface/lerobot/calibration \
#     bash setup-node.sh [checkout-dir]
#
# - installs uv if missing
# - clones the repo into checkout-dir (default ~/so101lab), or reuses the checkout the script runs from
# - uv sync with the node's extra (LeRobot pinned in pyproject.toml): "train" where nvidia-smi
#   exists (GPU desktop, CUDA torch), "robot" elsewhere (CPU torch). Override with EXTRAS=robot|train.
# - copies the calibration folder from CALIB_SRC (local dir or scp-style host:path) into
#   ~/.cache/huggingface/lerobot/calibration/, never overwriting a file that differs
# - checks the user can open serial ports and cameras, and the udev rule for /dev/so101_*
set -euo pipefail

CALIB_DST="${HF_LEROBOT_CALIBRATION:-$HOME/.cache/huggingface/lerobot/calibration}"
CALIB_FILES=(robots/so_follower/follower.json teleoperators/so_leader/leader.json)

log() { echo "==> $*"; }
die() { echo "error: $*" >&2; exit 1; }

# 1. uv
if ! command -v uv >/dev/null 2>&1; then
  log "installing uv"
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi
log "uv $(uv --version)"

# 2. repo
script_repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd || true)"
if [[ -n "$script_repo" && -f "$script_repo/pyproject.toml" ]] && grep -q '^name = "so101lab"' "$script_repo/pyproject.toml"; then
  repo="$script_repo"
  log "using existing checkout $repo"
else
  repo="${1:-$HOME/so101lab}"
  if [[ -d "$repo/.git" ]]; then
    log "updating $repo"
    git -C "$repo" pull --ff-only
  else
    [[ -n "${REPO_URL:-}" ]] || die "REPO_URL is not set and $repo is not a checkout"
    log "cloning $REPO_URL into $repo"
    git clone "$REPO_URL" "$repo"
  fi
fi

# 3. python deps
if [[ -z "${EXTRAS:-}" ]]; then
  EXTRAS=robot
  command -v nvidia-smi >/dev/null 2>&1 && EXTRAS=train
fi
extra_args=()
for e in $EXTRAS; do extra_args+=(--extra "$e"); done
log "uv sync ${extra_args[*]} (first run downloads torch, takes a while)"
(cd "$repo" && uv sync "${extra_args[@]}")

# 4. calibration
if [[ -n "${CALIB_SRC:-}" ]]; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  for f in "${CALIB_FILES[@]}"; do
    mkdir -p "$tmp/$(dirname "$f")"
    if [[ "$CALIB_SRC" == *:* ]]; then
      scp -q "$CALIB_SRC/$f" "$tmp/$f"
    else
      cp "$CALIB_SRC/$f" "$tmp/$f"
    fi
    dst="$CALIB_DST/$f"
    if [[ -f "$dst" ]]; then
      cmp -s "$tmp/$f" "$dst" || die "$dst exists and differs from $CALIB_SRC/$f: resolve by hand (calibration must be identical on every node)"
      log "calibration $f already up to date"
    else
      mkdir -p "$(dirname "$dst")"
      cp "$tmp/$f" "$dst"
      log "copied calibration $f"
    fi
  done
else
  log "CALIB_SRC not set: skipping calibration copy"
fi
for f in "${CALIB_FILES[@]}"; do
  [[ -f "$CALIB_DST/$f" ]] || echo "warning: missing $CALIB_DST/$f" >&2
done

# 5. device permissions (serial = dialout, or uucp on Arch; cameras = video) and udev symlinks
serial_group=dialout
getent group dialout >/dev/null || serial_group=uucp
for g in "$serial_group" video; do
  if getent group "$g" >/dev/null && ! id -nG | tr ' ' '\n' | grep -qx "$g"; then
    echo "warning: $USER is not in group '$g': sudo usermod -aG $g $USER, then log in again" >&2
  fi
done
if [[ ! -f /etc/udev/rules.d/99-so101.rules ]]; then
  echo "note: for /dev/so101_follower and /dev/so101_leader install the udev rule (GROUP=$serial_group):" >&2
  echo "      sudo cp $repo/deploy/udev/99-so101.rules /etc/udev/rules.d/ && sudo udevadm control --reload && sudo udevadm trigger" >&2
fi

# 6. .env
[[ -f "$repo/.env" ]] || echo "note: create $repo/.env from .env.example (HF_USER, HF_TOKEN, LEADER_PORT)"

log "done. Check: cd $repo && uv run lerobot-find-port"
