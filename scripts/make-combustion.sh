#!/usr/bin/env bash
# Generates the Combustion first-boot config for the robot node (openSUSE MicroOS on the Pi 5)
# from deploy/microos/combustion.sh.in.
#
#   scripts/make-combustion.sh [out-dir]        # default outputs/combustion
#
# Env (all optional):
#   NODE_HOSTNAME  default so101-pi
#   NODE_USER      default $USER
#   NODE_TZ        default Europe/Rome
#   SSH_PUBKEY     path to the public key, default ~/.ssh/id_ed25519.pub, then ~/.ssh/id_rsa.pub
#
# Writes <out-dir>/combustion/script (contains your SSH public key: out-dir must stay gitignored).
# It never touches block devices: it prints the commands to prepare the config USB stick.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE="$REPO_ROOT/deploy/microos/combustion.sh.in"
UDEV_RULES="$REPO_ROOT/deploy/udev/99-so101.rules"
OUT_DIR="${1:-$REPO_ROOT/outputs/combustion}"

die() { echo "error: $*" >&2; exit 1; }

NODE_HOSTNAME="${NODE_HOSTNAME:-so101-pi}"
NODE_USER="${NODE_USER:-$USER}"
NODE_TZ="${NODE_TZ:-Europe/Rome}"
if [[ -z "${SSH_PUBKEY:-}" ]]; then
  for k in "$HOME/.ssh/id_ed25519.pub" "$HOME/.ssh/id_rsa.pub"; do
    [[ -f "$k" ]] && { SSH_PUBKEY="$k"; break; }
  done
fi
[[ -n "${SSH_PUBKEY:-}" && -f "$SSH_PUBKEY" ]] || die "no SSH public key found; set SSH_PUBKEY=/path/to/key.pub"

[[ "$NODE_HOSTNAME" =~ ^[a-z0-9-]+$ ]] || die "NODE_HOSTNAME must match ^[a-z0-9-]+$"
[[ "$NODE_USER" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "NODE_USER must be a valid login name"
[[ "$NODE_TZ" =~ ^[A-Za-z0-9_+/-]+$ ]] || die "NODE_TZ looks invalid: $NODE_TZ"
key="$(head -n1 "$SSH_PUBKEY")"
[[ "$key" =~ ^(ssh-|ecdsa-|sk-) ]] || die "$SSH_PUBKEY does not look like a public key"
[[ "$key" != *PRIVATE* ]] || die "$SSH_PUBKEY is a private key"

shopt -u patsub_replacement 2>/dev/null || true   # bash 5.2: keep '&' literal in replacements
script="$(<"$TEMPLATE")"
script="${script//@NODE_HOSTNAME@/$NODE_HOSTNAME}"
script="${script//@NODE_USER@/$NODE_USER}"
script="${script//@NODE_TZ@/$NODE_TZ}"
script="${script//@SSH_PUBKEY@/$key}"
script="${script//@UDEV_RULES@/$(grep -v '^#' "$UDEV_RULES")}"
if grep -qE '@[A-Z_]+@' <<<"$script"; then die "unfilled placeholder left in the script"; fi

mkdir -p "$OUT_DIR/combustion"
printf '%s\n' "$script" > "$OUT_DIR/combustion/script"
chmod 755 "$OUT_DIR/combustion/script"
bash -n "$OUT_DIR/combustion/script"

cat <<EOF
Wrote $OUT_DIR/combustion/script (host $NODE_HOSTNAME, user $NODE_USER, key $SSH_PUBKEY)

Config USB stick (check the device with lsblk first: this erases it):
  sudo mkfs.vfat -n COMBUSTION /dev/sdX1
  sudo mount /dev/sdX1 /mnt && sudo cp -r $OUT_DIR/combustion /mnt/ && sudo umount /mnt

SD card (image: openSUSE-MicroOS.aarch64-RaspberryPi.raw.xz from
https://download.opensuse.org/ports/aarch64/tumbleweed/appliances/):
  xzcat openSUSE-MicroOS.aarch64-RaspberryPi.raw.xz | sudo dd of=/dev/mmcblkX bs=4M status=progress conv=fsync

Boot the Pi with both inserted; then: ssh $NODE_USER@$NODE_HOSTNAME (or the DHCP address).
EOF
