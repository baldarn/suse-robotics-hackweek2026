#!/usr/bin/env bash
# Manual async-inference run from the robot node (R3 Step 4). Ctrl-C ends the run;
# the arm stays under torque (disable_torque_on_disconnect=false).
#   scripts/robot-client.sh <policy_repo> "<instruction>" [extra flags]
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
[[ $# -ge 2 ]] || die "usage: $0 <policy_repo> <instruction> [extra flags]"
policy_repo="$1"; instruction="$2"; shift 2
load_env
load_robot_config
[[ -n "$POLICY_SERVER" ]] || die "policy_server is empty in $ROBOT_CONFIG"
cd "$REPO_ROOT"
run uv run --no-sync python -m lerobot.async_inference.robot_client \
  --robot.type="$ROBOT_TYPE" --robot.id="$ROBOT_ID" --robot.port="$ROBOT_PORT" \
  --robot.disable_torque_on_disconnect=false \
  --robot.cameras="$CAMERAS_ARG" \
  --server_address="$POLICY_SERVER" \
  --policy_type="${POLICY_TYPE:-act}" \
  --pretrained_name_or_path="$policy_repo" \
  --policy_device=cuda \
  --client_device=cpu \
  --actions_per_chunk="${ACTIONS_PER_CHUNK:-50}" \
  --chunk_size_threshold="${CHUNK_SIZE_THRESHOLD:-0.5}" \
  --task="$instruction" \
  --fps="$ROBOT_FPS" \
  "$@"
