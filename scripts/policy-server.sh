#!/usr/bin/env bash
# LeRobot async-inference policy server on the desktop (GPU), listening on 0.0.0.0:8081.
# The robot client chooses the policy; the server loads it on connection.
#   scripts/policy-server.sh [extra flags]
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
cd "$REPO_ROOT"
run uv run --no-sync python -m lerobot.async_inference.policy_server \
  --host=0.0.0.0 --port="${POLICY_SERVER_PORT:-8081}" --fps="${FPS:-30}" \
  "$@"
