#!/usr/bin/env bash
# ACT training on the desktop GPU; pushes the model to $HF_USER/act_so101_<task>_<version>.
#   scripts/train-act.sh <task> <version> [extra lerobot-train flags, e.g. --steps=50000]
# Each new version is a new repo (_v1, _v2, ...): the catalog points to a repo, not a revision.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
[[ $# -ge 2 ]] || die "usage: $0 <task> <version> [extra flags]"
task="$1"; version="$2"; shift 2
[[ "$version" =~ ^v[0-9]+$ ]] || die "version must look like v1, v2, ..."
load_env
require_env HF_USER
cd "$REPO_ROOT"
run uv run --no-sync lerobot-train \
  --policy.type=act \
  --dataset.repo_id="$HF_USER/so101_$task" \
  --output_dir="outputs/act_${task}_${version}" \
  --job_name="act_so101_${task}_${version}" \
  --policy.device=cuda \
  --policy.push_to_hub=true \
  --policy.repo_id="$HF_USER/act_so101_${task}_${version}" \
  "$@"
