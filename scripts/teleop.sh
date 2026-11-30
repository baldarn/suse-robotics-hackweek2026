#!/usr/bin/env bash
# Teleoperation leader -> follower, ports from robot.yaml (follower) and .env (LEADER_PORT).
#   scripts/teleop.sh [extra lerobot-teleoperate flags]
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
require_env LEADER_PORT
load_robot_config
cd "$REPO_ROOT"
run uv run --no-sync lerobot-teleoperate \
  --robot.type="$ROBOT_TYPE" --robot.id="$ROBOT_ID" --robot.port="$ROBOT_PORT" \
  --robot.disable_torque_on_disconnect=false \
  --teleop.type="${TELEOP_TYPE:-so101_leader}" --teleop.id="${TELEOP_ID:-leader}" --teleop.port="$LEADER_PORT" \
  "$@"
