# SO-101 Runbook

Hands-on procedures for the robot (plan Phase 0, tasks R1–R3) and the commands that were actually used.
Sections marked **TO FILL** are completed at the robot. If a command behaves differently from what is
written here, fix it here: this file is the source of truth for LeRobot commands, and Phase 1 code reads it.

## Topology

| Node | Role | Connected |
|---|---|---|
| Raspberry Pi 5 | robot node: teleop, recording, robot client, robotd | follower (USB serial), wrist + front cameras (USB), leader during recording |
| Desktop RTX 3090 | training, policy server (`:8081`), K3s server, MCP | — |
| Laptop | where the calibration originally lives | — |

## LeRobot version and verified facts

LeRobot is pinned in `pyproject.toml` (`lerobot[feetech,async]==0.4.4`, the `async` extra provides gRPC
for async inference). The facts below were checked against the 0.4.4 source. On the robot,
confirm them with `--help` (R1 Step 3).

| Topic | Value in 0.4.4 | Note |
|---|---|---|
| Robot type (CLI) | `--robot.type=so101_follower` | **differs from the plan** (`so_follower` is the class name, not a registry name) |
| Teleop type (CLI) | `--teleop.type=so101_leader` | **differs from the plan** (`so_leader`) |
| Calibration path | `~/.cache/huggingface/lerobot/calibration/robots/so_follower/<id>.json`, `teleoperators/so_leader/<id>.json` | folder = class `name`, so the existing files work unchanged with `--robot.id=follower` / `--teleop.id=leader`; override with `HF_LEROBOT_CALIBRATION` |
| Torque on disconnect | `--robot.disable_torque_on_disconnect=false` | default is `true` (the arm drops!) |
| Cameras flag | `--robot.cameras='{"wrist": {"type": "opencv", "index_or_path": "/dev/v4l/by-id/...", "width": 640, "height": 480, "fps": 30}, "front": {...}}'` | JSON is valid YAML for draccus; `index_or_path` accepts an int or a path |
| Policy server | `python -m lerobot.async_inference.policy_server --host --port --fps --inference_latency --obs_queue_timeout` | default port 8080, we use 8081 (robotd uses 8080) |
| Robot client | `python -m lerobot.async_inference.robot_client` with `--robot.*`, `--server_address`, `--policy_type`, `--pretrained_name_or_path`, `--policy_device`, `--client_device`, `--actions_per_chunk` (**required, no default**), `--chunk_size_threshold`, `--task`, `--fps`, `--aggregate_fn_name` | on Ctrl-C/SIGINT the `finally` block calls `robot.disconnect()`, so the torque flag applies |
| Record | `lerobot-record` with `--dataset.repo_id --dataset.single_task --dataset.num_episodes --dataset.episode_time_s --dataset.reset_time_s --dataset.fps --dataset.vcodec --dataset.push_to_hub --resume` | default `vcodec=libsvtav1`; also `h264`, `hevc`, `auto` |
| Train | `lerobot-train --policy.type=act --dataset.repo_id --output_dir --job_name --policy.device --policy.push_to_hub --policy.repo_id --steps --batch_size` | defaults: 100k steps, batch 8, checkpoint every 20k |
| Dataset viewer | `lerobot-dataset-viz --repo-id <repo> --episode-index 0` | rerun |
| Other CLIs | `lerobot-find-port`, `lerobot-find-cameras`, `lerobot-calibrate`, `lerobot-replay`, `lerobot-info` | |

Python 3.12, torch 2.10 (pypi provides aarch64 wheels for the Pi and CUDA wheels for the desktop).

## Scripts

All scripts read the follower port and cameras from `deploy/k8s/robotd/robot.yaml` (override with
`ROBOT_CONFIG`) and `HF_USER`, `HF_TOKEN`, `LEADER_PORT` from `.env` (see `.env.example`).
`DRY_RUN=1` prints the command without running it. Extra arguments are passed through to LeRobot.

| Script | Where | What |
|---|---|---|
| `scripts/setup-node.sh` | Pi, desktop | uv, clone, `uv sync --extra robot`, copy calibration, check `dialout`/`video` groups |
| `scripts/teleop.sh` | Pi | `lerobot-teleoperate` leader → follower |
| `scripts/record.sh <task> <n> "<instruction>"` | Pi | `lerobot-record` into `$HF_USER/so101_<task>`, 30 s episodes, 10 s reset, push to the Hub; `RESUME=1` to append |
| `scripts/train-act.sh <task> <vN>` | desktop | `lerobot-train` ACT → `outputs/act_<task>_<vN>`, push to `$HF_USER/act_so101_<task>_<vN>` |
| `scripts/policy-server.sh` | desktop | policy server on `0.0.0.0:8081` |
| `scripts/robot-client.sh <policy_repo> "<instruction>"` | Pi | manual async inference run; Ctrl-C to end, the arm stays under torque |

---

## R1 — Pi 5, LeRobot and command verification

### Step 1: OS on the Pi (timebox: half a day)

First choice: SLE Micro or openSUSE MicroOS/Tumbleweed aarch64. Check, in this order:

- [ ] boots on the Pi 5, network ok
- [ ] USB serial: follower appears in `/dev/serial/by-id/` (CH340/CH343 driver)
- [ ] V4L2: both cameras in `/dev/v4l/by-id/`, a frame can be grabbed (`lerobot-find-cameras opencv`)
- [ ] Python 3.12 via uv works (`uv python install 3.12`); on transactional systems (MicroOS/SLE Micro), install base
      packages with `transactional-update pkg install git curl` + reboot
- [ ] K3s agent installs (can be checked later, Task 8)

Fallback after half a day: Raspberry Pi OS 64-bit (Bookworm or newer).

**TO FILL**

- Chosen OS and version:
- Problems found and how they were solved:
- Time spent:

### Step 2: node setup

On the Pi and on the desktop (calibration from the laptop):

```bash
curl -LO <raw URL of scripts/setup-node.sh>   # or copy it with scp until the repo is published
REPO_URL=<git url> CALIB_SRC=<laptop-host>:.cache/huggingface/lerobot/calibration bash setup-node.sh
cd ~/so101lab && cp .env.example .env && $EDITOR .env
```

The script refuses to overwrite a calibration file that differs: the calibration must be identical everywhere.

**TO FILL** — problems with setup-node.sh on each node:

### Step 3: verify command names

On the Pi, with the venv:

```bash
uv run lerobot-find-port
uv run lerobot-find-cameras opencv
uv run lerobot-teleoperate --help
uv run lerobot-record --help
uv run lerobot-train --help          # on the desktop
uv run python -m lerobot.async_inference.policy_server --help
uv run python -m lerobot.async_inference.robot_client --help
```

- [ ] the "LeRobot version and verified facts" table matches (in particular `so101_follower`, `so101_leader`,
      `--robot.disable_torque_on_disconnect`, `--actions_per_chunk`)
- [ ] `--robot.cameras` with the JSON shape above is accepted (`DRY_RUN=1 scripts/record.sh ...` gives the exact command)

**TO FILL** — differences found:

### Step 4: teleop from the Pi

Put stable ports in `robot.yaml` (`port:`) and `.env` (`LEADER_PORT=`), then:

```bash
scripts/teleop.sh
```

Expected: the follower tracks the leader; after Ctrl-C the follower stays under torque.

**TO FILL** — follower port, leader port, result:

---

## R2 — Cameras, workstation and task 1 dataset

### Step 1: workstation

- Wrist and front cameras mounted firmly; they are **never moved** between recording and inference.
- 15×15 cm zone and box position marked with tape.
- Third camera for the demo video placed so it is not in the policy cameras' view.

**TO FILL** — photo of the workstation: `docs/img/workstation.jpg`

### Step 2: stable camera devices

```bash
ls -l /dev/v4l/by-id/
uv run lerobot-find-cameras opencv
```

Use the `...-video-index0` entries (the capture node) in `robot.yaml`, 640×480 @ 30 fps. If two cameras
are the same model and get the same by-id name, use `/dev/v4l/by-path/...` (bound to the USB port: never
swap the cables).

**TO FILL** — wrist device, front device, measured fps:

### Step 3–4: test episodes

```bash
scripts/record.sh cube_to_box 2 "Put the cube in the box"
uv run lerobot-dataset-viz --repo-id $HF_USER/so101_cube_to_box --episode-index 0
```

Expected: both cameras sharp, joints consistent. If the video encoding after each episode takes longer
than the 10 s reset on the Pi, use `VCODEC=h264` (or `--dataset.streaming_encoding=true`) and note it here.
Delete the test dataset afterwards (local folder in `~/.cache/huggingface/lerobot/` and the Hub repo), or
record the real data into a separate repo.

**TO FILL** — encoding time per episode, chosen vcodec:

### Step 5: 50 `cube_to_box` episodes

```bash
scripts/record.sh cube_to_box 10 "Put the cube in the box"            # first batch
RESUME=1 scripts/record.sh cube_to_box 10 "Put the cube in the box"   # following batches
```

Checklist: cover the zone uniformly (mentally split it into a 3×3 grid and rotate positions), alternate 2–3
colors, ~10 episodes with distractor objects, lighting similar to the demo. Same instruction text in every
batch. Check with `--resume` whether `num_episodes` means "additional" or "total" on 0.4.4.

**TO FILL** — sessions (date, episodes, notes), final episode count:

---

## R3 — ACT training and async inference test

### Step 1–2: training (desktop, overnight)

```bash
scripts/train-act.sh cube_to_box v1
```

Expected: decreasing loss, model on `$HF_USER/act_so101_cube_to_box_v1`. If the output folder already exists,
lerobot-train refuses to start: use a new version or `--resume=true`.

**TO FILL** — steps, time, final loss:

### Step 3–4: async inference Pi ↔ desktop

On the desktop:

```bash
scripts/policy-server.sh
```

Set `policy_server: <desktop>:8081` in `robot.yaml`, then on the Pi:

```bash
scripts/robot-client.sh $HF_USER/act_so101_cube_to_box_v1 "Put the cube in the box"
```

Expected: the arm attempts the task; after Ctrl-C it stays under torque. Tunables: `ACTIONS_PER_CHUNK`
(default 50, must be ≤ the ACT `chunk_size`, 100 by default), `CHUNK_SIZE_THRESHOLD` (0.5).

Fallback (if the Pi ↔ desktop chain can't be made to work within half a day: latency, camera bandwidth, drivers):
follower and cameras on the desktop, `robot.yaml` with the desktop's devices, same scripts.

**TO FILL** — open port in the desktop firewall, observed latency/fps, fallback used yes/no:

### Step 5: 10 informal attempts

| # | Result | Notes |
|---|---|---|
| 1 | | |
| 2 | | |
| 3 | | |
| 4 | | |
| 5 | | |
| 6 | | |
| 7 | | |
| 8 | | |
| 9 | | |
| 10 | | |

Below 5/10 → 30 more episodes (`RESUME=1 scripts/record.sh ...`) and `scripts/train-act.sh cube_to_box v2`.

## Plan deviations (Phase 0)

- Robot/teleop types are `so101_follower` / `so101_leader` (plan: `so_follower` / `so_leader`). Task 1's
  `RobotSettings.robot_type` defaults to `so101_follower`, and Task 2's test expects `--robot.type=so101_follower`.
- `robot_client` needs `--actions_per_chunk` (required) and `--client_device`; Task 2's argv gets
  `--actions_per_chunk=50` and `--client_device=cpu` as well.
- `lerobot[feetech,async]==0.4.4` instead of `lerobot[feetech]`: async inference needs gRPC.
- A minimal `pyproject.toml` (with only `pyyaml` and the `robot` extra) is created now, because
  `setup-node.sh` needs it; Task 1 extends it.
- Extra scripts beyond the plan: `scripts/lib.sh` (shared `.env`/`robot.yaml` reading), `scripts/teleop.sh`,
  `scripts/robot-client.sh` (manual R3 Step 4 run with the same argv Task 2 will generate).
