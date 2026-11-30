# shellcheck shell=bash
# Common helpers for the scripts in this folder. Source it, don't run it.
#
# - loads .env (HF_USER, HF_TOKEN, LEADER_PORT, ...) without echoing it
# - reads robot.yaml (ROBOT_CONFIG, default deploy/k8s/robotd/robot.yaml)
#   and exports ROBOT_TYPE, ROBOT_ID, ROBOT_PORT, ROBOT_FPS, POLICY_HOST, CAMERAS_ARG
# - run: executes a command, or only prints it with DRY_RUN=1

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROBOT_CONFIG="${ROBOT_CONFIG:-$REPO_ROOT/deploy/k8s/robotd/robot.yaml}"

die() { echo "error: $*" >&2; exit 1; }

load_env() {
  if [[ -f "$REPO_ROOT/.env" ]]; then
    set -a
    # shellcheck disable=SC1091
    source "$REPO_ROOT/.env"
    set +a
  fi
}

require_env() {
  local name
  for name in "$@"; do
    [[ -n "${!name:-}" ]] || die "$name is not set (put it in $REPO_ROOT/.env, see .env.example)"
  done
}

# Reads robot.yaml with the project's Python (PyYAML comes with lerobot).
# CAMERAS_ARG is the value for --robot.cameras, e.g.
# {"wrist": {"type": "opencv", "index_or_path": "/dev/v4l/by-id/...", "width": 640, "height": 480, "fps": 30}, ...}
load_robot_config() {
  [[ -f "$ROBOT_CONFIG" ]] || die "robot config not found: $ROBOT_CONFIG"
  local out
  out="$(cd "$REPO_ROOT" && uv run --no-sync python - "$ROBOT_CONFIG" <<'PY'
import json, shlex, sys
import yaml

cfg = yaml.safe_load(open(sys.argv[1]))
cams = {
    c["name"]: {
        "type": "opencv",
        "index_or_path": c["device"],
        "width": c.get("width", 640),
        "height": c.get("height", 480),
        "fps": c.get("fps", 30),
    }
    for c in cfg.get("cameras", [])
}
values = {
    "ROBOT_TYPE": cfg.get("robot_type", "so101_follower"),
    "ROBOT_ID": cfg.get("robot_id", "follower"),
    "ROBOT_PORT": cfg["port"],
    "ROBOT_FPS": str(cfg.get("fps", 30)),
    "POLICY_HOST": cfg.get("policy_server", ""),
    "CAMERAS_ARG": json.dumps(cams),
}
for k, v in values.items():
    print(f"export {k}={shlex.quote(str(v))}")
PY
)" || die "cannot read $ROBOT_CONFIG"
  eval "$out"
}

run() {
  if [[ "${DRY_RUN:-0}" == "1" ]]; then
    printf '%q ' "$@"; echo
  else
    "$@"
  fi
}

# Contract shared by lerobot-policy-server and lerobot-rollout (--inference.semantics):
# the two sides must use the same string, and it changes only if the meaning of the
# state/action values changes (e.g. joint units).
SEMANTICS="${SEMANTICS:-so101-follower-joint-pos-v1}"

validate_deployment() {
  [[ "$1" =~ ^[a-z0-9_]+$ ]] || die "deployment must match ^[a-z0-9_]+$ (use the task name)"
}
