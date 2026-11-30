#!/usr/bin/env bash
# Records teleoperated episodes into $HF_USER/so101_<task> and pushes them to the Hub.
#   scripts/record.sh <task> <n_episodes> "<instruction>" [extra lerobot-record flags]
#   RESUME=1 scripts/record.sh ...   # append to an existing local dataset
#   VCODEC=h264 scripts/record.sh ... # if video encoding on the Pi is slower than the reset
# Cameras and follower port from robot.yaml; HF_USER, LEADER_PORT from .env.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
[[ $# -ge 3 ]] || die "usage: $0 <task> <n_episodes> <instruction> [extra flags]"
task="$1"; n="$2"; instruction="$3"; shift 3
[[ "$task" =~ ^[a-z0-9_]+$ ]] || die "task must match ^[a-z0-9_]+$"
[[ "$n" =~ ^[0-9]+$ ]] || die "n_episodes must be a number"
load_env
require_env HF_USER LEADER_PORT
load_robot_config
codec_args=()
[[ -n "${VCODEC:-}" ]] && codec_args=(--dataset.rgb_encoder.vcodec="$VCODEC")
cd "$REPO_ROOT"
run uv run --no-sync lerobot-record \
  --robot.type="$ROBOT_TYPE" --robot.id="$ROBOT_ID" --robot.port="$ROBOT_PORT" \
  --robot.disable_torque_on_disconnect=false \
  --robot.cameras="$CAMERAS_ARG" \
  --teleop.type="${TELEOP_TYPE:-so101_leader}" --teleop.id="${TELEOP_ID:-leader}" --teleop.port="$LEADER_PORT" \
  --dataset.repo_id="$HF_USER/so101_$task" \
  --dataset.single_task="$instruction" \
  --dataset.num_episodes="$n" \
  --dataset.fps="$ROBOT_FPS" \
  --dataset.episode_time_s="${EPISODE_TIME_S:-30}" \
  --dataset.reset_time_s="${RESET_TIME_S:-10}" \
  "${codec_args[@]}" \
  --dataset.push_to_hub=true \
  --resume="$([[ "${RESUME:-0}" == 1 ]] && echo true || echo false)" \
  "$@"
