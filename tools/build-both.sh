#!/usr/bin/env bash
# build-both.sh — build every device image in one run, in order, from one host.
#
# Each DEVICE gets the full pipeline the Makefile exposes:
#
#     make packages -> make kernel -> make build -> make sd-image [-> make publish-image]
#
# The per-SoC outputs (build/kernel/<soc>, build/image/<soc>, build/localrepo/<soc>)
# sit side by side, but build/rootfs is SHARED: every `make build` re-extracts the
# base rootfs from scratch, so a device is fully finished (image assembled) before
# the next device's build wipes that rootfs. One device at a time, never parallel.
#
# Usage:
#   sudo tools/build-both.sh                     # DEVICES="sm8750 sm8250"
#   DEVICES="sm8250" sudo -E tools/build-both.sh # one target
#   PUBLICAR=1 tools/build-both.sh               # also compress + checksum + upload
#                                                # (needs rclone; see publish-image.sh)
#
# Env:
#   DEVICES   space-separated image targets (default: "sm8750 sm8250")
#   PUBLICAR  1 = run `make publish-image` after each sd-image (default: 0)
#   LOG_DIR   where per-run logs go (default: build/logs)
#
# Real build errors abort the run (set -e); the phase and device are named in the
# failure message. Non-fatal package warnings do not stop it. No secrets here.

set -euo pipefail
IFS=$'\n\t'

DEVICES="${DEVICES:-sm8750 sm8250}"
PUBLICAR="${PUBLICAR:-0}"

POCKNIX_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${POCKNIX_ROOT}"

LOG_DIR="${LOG_DIR:-${POCKNIX_ROOT}/build/logs}"
mkdir -p "${LOG_DIR}"
STAMP="$(date +%Y%m%d-%H%M%S)"

log() { printf '\033[1;34m==>\033[0m [%s] %s\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

[ -f "${POCKNIX_ROOT}/Makefile" ] || die "no Makefile at ${POCKNIX_ROOT}"
command -v make >/dev/null 2>&1 || die "make not found"

# Validate every device upfront: a typo in DEVICES must fail before hours of build.
# (IFS below is newline/tab, so split DEVICES explicitly on whitespace.)
IFS=' ' read -r -a DEVICE_LIST <<< "${DEVICES}"
[ "${#DEVICE_LIST[@]}" -gt 0 ] || die "DEVICES is empty"
for dev in "${DEVICE_LIST[@]}"; do
  [ -f "${POCKNIX_ROOT}/devices/${dev}/profile.conf" ] \
    || die "unknown DEVICE '${dev}' (no devices/${dev}/profile.conf)"
done

# The build needs root (chroot/mount/loop). Re-exec through sudo when we are not
# already root — but only if sudo can run without a prompt (this may run detached
# in the background, where a password prompt would just hang).
if [ "$(id -u)" -ne 0 ]; then
  if sudo -n true 2>/dev/null; then
    exec sudo -E "$0" "$@"
  fi
  die "run as root, or with passwordless sudo (build needs chroot/mount)"
fi
SUDO=()

PHASE="start"
CURRENT_DEVICE=""
on_exit() {
  local rc=$?
  if [ "${rc}" -ne 0 ] && [ -n "${CURRENT_DEVICE}" ]; then
    printf '\n\033[1;31m==>\033[0m build-both ABORTED in phase "%s" for DEVICE=%s (exit %s)\n' \
      "${PHASE}" "${CURRENT_DEVICE}" "${rc}" >&2
  fi
  exit "${rc}"
}
trap on_exit EXIT

# Run one pipeline step, teeing its output to the run log (pipefail keeps the
# step's real exit status). $1 = label, rest = command.
run_step() {
  local label="$1"; shift
  PHASE="${label}"
  log "DEVICE=${CURRENT_DEVICE} -> ${label}"
  local t0=${SECONDS}
  "$@" 2>&1 | tee -a "${LOG_FILE}"
  local rc=${PIPESTATUS[0]}
  [ "${rc}" -eq 0 ] || die "${label} failed for DEVICE=${CURRENT_DEVICE} (exit ${rc}) — see ${LOG_FILE}"
  log "DEVICE=${CURRENT_DEVICE} <- ${label} OK ($((SECONDS - t0))s)"
}

log "devices: ${DEVICES} | publish: ${PUBLICAR} | root: ${POCKNIX_ROOT}"
df -h "${POCKNIX_ROOT}/build" | tail -1 | awk '{printf "==> build disk: %s used of %s, %s free (%s)\n", $3, $2, $4, $5}'

for dev in "${DEVICE_LIST[@]}"; do
  CURRENT_DEVICE="${dev}"
  export DEVICE="${dev}"
  LOG_FILE="${LOG_DIR}/build-${dev}-${STAMP}.log"
  : > "${LOG_FILE}"
  log "===== DEVICE=${dev} (log: ${LOG_FILE}) ====="
  local_start=${SECONDS}

  run_step "packages"      "${SUDO[@]}" make packages
  run_step "kernel"        "${SUDO[@]}" make kernel
  run_step "build"         "${SUDO[@]}" make build
  run_step "sd-image"      "${SUDO[@]}" make sd-image

  local soc
  soc="$(unset SOC; . "devices/${dev}/profile.conf" >/dev/null 2>&1; printf '%s' "${SOC:-}")"
  soc="${soc:-${dev}}"
  img="${POCKNIX_ROOT}/build/image/${soc}/pocknix-${soc}-sd.img"
  [ -f "${img}" ] || die "sd-image finished but ${img} is missing"
  log "image: ${img} ($(du -h "${img}" | cut -f1))"

  if [ "${PUBLICAR}" = "1" ]; then
    run_step "publish-image" "${SUDO[@]}" make publish-image
  fi

  log "===== DEVICE=${dev} done in $((SECONDS - local_start))s ====="
done

CURRENT_DEVICE=""
trap - EXIT
log "all devices built: ${DEVICES}${PUBLICAR:+ (publish: ${PUBLICAR})}"
