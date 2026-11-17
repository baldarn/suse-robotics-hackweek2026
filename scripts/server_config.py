"""Write a lerobot-policy-server (LeRobot 0.7.0) config for one deployment.

The remote-inference server needs an explicit contract: the observation features it
accepts and the action it returns, with names, shapes and a shared `semantics` string.
The robot side (lerobot-rollout) derives the same contract from the robot config, so
we build it from robot.yaml: state/action = the 6 SO-101 joint positions, one RGB
feature per camera (H, W, 3).

    python scripts/server_config.py --robot-config deploy/k8s/robotd/robot.yaml \
        --deployment cube_to_box --policy-repo user/act_so101_cube_to_box_v1 \
        --port 7447 --out /tmp/cube_to_box.yaml
"""

import argparse
from pathlib import Path

import yaml

JOINTS = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]


def build(robot_cfg: dict, deployment: str, policy_repo: str, port: int, device: str, semantics: str) -> dict:
    names = [f"{j}.pos" for j in JOINTS]
    features = [
        {"name": "observation.state", "shape": [len(names)], "dtype": "float32", "names": names, "semantics": semantics}
    ]
    for cam in robot_cfg["cameras"]:
        features.append(
            {
                "name": f"observation.images.{cam['name']}",
                "shape": [cam.get("height", 480), cam.get("width", 640), 3],
                "dtype": "uint8",
                "kind": "rgb",
                "semantics": semantics,
            }
        )
    return {
        "deployment": deployment,
        "semantics": semantics,
        "robot_type": "so_follower",
        "model": {"repo_or_path": policy_repo, "device": device},
        "execution": {"action_fps": float(robot_cfg.get("fps", 30))},
        "zenoh": {"listen_endpoints": [f"tcp/0.0.0.0:{port}"]},
        "features": features,
        "action_feature": {
            "name": "action",
            "shape": [len(names)],
            "dtype": "float32",
            "names": names,
            "semantics": semantics,
        },
    }


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--robot-config", type=Path, required=True)
    p.add_argument("--deployment", required=True)
    p.add_argument("--policy-repo", required=True)
    p.add_argument("--port", type=int, default=7447)
    p.add_argument("--device", default="cuda")
    p.add_argument("--semantics", default="so101-follower-joint-pos-v1")
    p.add_argument("--out", type=Path, required=True)
    a = p.parse_args()
    cfg = build(yaml.safe_load(a.robot_config.read_text()), a.deployment, a.policy_repo, a.port, a.device, a.semantics)
    a.out.write_text(yaml.safe_dump(cfg, sort_keys=False))


if __name__ == "__main__":
    main()
