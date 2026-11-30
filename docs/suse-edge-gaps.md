# SUSE Edge gap analysis for robotics

Running log (plan Task 12): every manual step needed to run the SO-101 robot on the SUSE edge stack, one
entry each: what, why, how long it took. Mapped to SUSE Edge components and product fixes on Friday.

| Date | Area | Gap | Workaround | Time lost |
|---|---|---|---|---|
| Nov 20 | OS image | No SL Micro / Leap Micro (≤ 6.2) image for the Raspberry Pi 5. | openSUSE MicroOS (same immutable, transactional model) on a Tumbleweed base. | planning only |
| Nov 30 | Provisioning | Combustion config must be hand-written (user, SSH key, groups, sudo, udev rules) and copied to a USB stick labelled `COMBUSTION`; no robot-node profile exists. | `deploy/microos/combustion.sh.in` + `scripts/make-combustion.sh`. | ~1 h |
| Nov 30 | Hardware support | Pi 5 did not boot MicroOS (no diagnosis done: EEPROM / U-Boot suspected); the same SD booted on a Pi 4 at once. | Pi 4. | ~1 h |
| Nov 30 | Networking | Node hostname not resolvable on the LAN: no mDNS (avahi) in the image and the router doesn't register DHCP names. | Use the DHCP address; reserve it on the router. | ~10 min |
| Nov 30 | Python stack | `lerobot[core-scripts]` → `pynput` → `evdev` has no aarch64 wheel: building it needs `gcc` + kernel headers, i.e. `transactional-update pkg install` and a reboot on an immutable OS. | Added `gcc linux-glibc-devel` to the Combustion template. | ~20 min |
| Nov 30 | Python stack | PyTorch 2.10 aarch64 wheels crash with SIGILL on the Pi 4 (Cortex-A72 is plain ARMv8.0: no LSE/fp16/dotprod). The failure is silent: the process dies before printing anything. | `torch<2.10` on aarch64 in `pyproject.toml` (2.7.1–2.9.1 verified). | ~45 min |
| Nov 30 | Lifecycle | MicroOS auto-updates and `rebootmgr` reboots the node in its maintenance window: a robot can't be rebooted mid-task. | Not done yet: maintenance window / reboot gated on robotd being idle. | — |
| Nov 30 | Hardware I/O | Follower servo bus (Feetech STS3215, 12 V, 1 Mbit/s, CH343 USB adapter) loses 40–50% of sync reads when driven from the Pi 4, 0% from an x86 PC with the same cables; the 5 V leader is clean on both. Not caused by the Pi's power supply (changed, no effect). Suspects: USB/ground noise between the 12 V servo supply and the Pi. | Dropped the Pi as robot node for the hackweek; arm on the PC. `scripts/bus_health.py` measures it. | ~1.5 h |

## Seed list (from the plan, not yet hit)

- No packaged / supported LeRobot or ROS 2.
- Serial and camera access from pods needs `privileged` + hostPath `/dev`.
- RT kernel tuning documented only for telco.
- Fleet rolls out manifests but knows nothing about model versions, pre-rollout evaluation, or rollback on a
  worse success rate.
