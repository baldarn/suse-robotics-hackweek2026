"""Bus reliability test: N single reads per motor (IDs 1-6) and N sync reads, counts timeouts.
Usage: uv run --no-sync python scripts/bus_health.py /dev/so101_follower [N]
Also prints each motor's voltage and temperature (once)."""
import sys
import time

from lerobot.motors import Motor, MotorNormMode, SerialMotorsBus

port = sys.argv[1] if len(sys.argv) > 1 else "/dev/so101_follower"
n = int(sys.argv[2]) if len(sys.argv) > 2 else 200
ids = range(1, 7)
names = [f"m{i}" for i in ids]
bus = SerialMotorsBus(
    port=port,
    motors={f"m{i}": Motor(i, "sts3215", MotorNormMode.RANGE_M100_100) for i in ids},
)
bus.connect(handshake=False)
try:
    for name in names:
        info = {}
        for reg in ("Present_Voltage", "Present_Temperature"):
            try:
                info[reg] = bus.read(reg, name, normalize=False, num_retry=3)
            except Exception as e:  # noqa: BLE001
                info[reg] = f"ERR {type(e).__name__}"
        print(name, info)

    single_fail = {name: 0 for name in names}
    t0 = time.monotonic()
    for _ in range(n):
        for name in names:
            try:
                bus.read("Present_Position", name, normalize=False)
            except Exception:  # noqa: BLE001
                single_fail[name] += 1
    t_single = time.monotonic() - t0

    sync_fail = 0
    t0 = time.monotonic()
    for _ in range(n):
        try:
            bus.sync_read("Present_Position", names, normalize=False)
        except Exception:  # noqa: BLE001
            sync_fail += 1
    t_sync = time.monotonic() - t0

    print(f"{port}: single-read failures out of {n} each: {single_fail} ({t_single / (n * 6) * 1000:.1f} ms/read)")
    print(f"{port}: sync-read failures: {sync_fail}/{n} ({t_sync / n * 1000:.1f} ms/sync_read)")
finally:
    bus.disconnect(disable_torque=False)
