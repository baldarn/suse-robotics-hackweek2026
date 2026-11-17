#!/usr/bin/env bash
# One autonomous episode from the robot node, policy served remotely by the desktop
# (scripts/policy-server.sh). Ends after DURATION seconds (default 30) or Ctrl-C; LeRobot then
# brings the arm back to its starting position and disconnects keeping torque on.
#   scripts/rollout.sh <deployment> "<instruction>" [extra lerobot-rollout flags]
#   POLICY_PORT=7448 scripts/rollout.sh box_to_zone "Take the cube out of the box and put it back in the zone"
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
[[ $# -ge 2 ]] || die "usage: $0 <deployment> <instruction> [extra flags]"
deployment="$1"; instruction="$2"; shift 2
validate_deployment "$deployment"
load_env
load_robot_config
[[ -n "$POLICY_HOST" && "$POLICY_HOST" != CHANGE-ME* ]] || die "set policy_server (desktop host) in $ROBOT_CONFIG"
cd "$REPO_ROOT"
run uv run --no-sync lerobot-rollout \
  --robot.type="$ROBOT_TYPE" --robot.id="$ROBOT_ID" --robot.port="$ROBOT_PORT" \
  --robot.disable_torque_on_disconnect=false \
  --robot.cameras="$CAMERAS_ARG" \
  --strategy.type=base \
  --inference.type=remote \
  --inference.endpoint="tcp/$POLICY_HOST:${POLICY_PORT:-7447}" \
  --inference.deployment="$deployment" \
  --inference.semantics="$SEMANTICS" \
  --inference.encoding="${ENCODING:-jpeg}" \
  --task="$instruction" \
  --fps="$ROBOT_FPS" \
  --duration="${DURATION:-30}" \
  "$@"
