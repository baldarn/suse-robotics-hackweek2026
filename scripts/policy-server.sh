#!/usr/bin/env bash
# LeRobot 0.7.0 policy server on the desktop GPU: ONE model per process, fixed at startup.
# Run one per task, each on its own port (the deployment name is the task name).
#   scripts/policy-server.sh <deployment> <policy_repo_or_path> [port]   # default port $POLICY_PORT or 7447
#   scripts/policy-server.sh cube_to_box $HF_USER/act_so101_cube_to_box_v1 7447
#   scripts/policy-server.sh box_to_zone $HF_USER/act_so101_box_to_zone_v1 7448
# DEVICE=cpu to test without a GPU. Extra flags after the port are passed to lerobot-policy-server.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
[[ $# -ge 2 ]] || die "usage: $0 <deployment> <policy_repo_or_path> [port] [extra flags]"
deployment="$1"; policy="$2"; shift 2
port="${POLICY_PORT:-7447}"
if [[ $# -gt 0 && "$1" =~ ^[0-9]+$ ]]; then port="$1"; shift; fi
validate_deployment "$deployment"
load_env
cd "$REPO_ROOT"
mkdir -p outputs/policy-server
cfg="outputs/policy-server/$deployment.yaml"
uv run --no-sync python scripts/server_config.py --robot-config "$ROBOT_CONFIG" \
  --deployment "$deployment" --policy-repo "$policy" --port "$port" \
  --device "${DEVICE:-cuda}" --semantics "$SEMANTICS" --out "$cfg"
run uv run --no-sync lerobot-policy-server --config_path="$cfg" "$@"
