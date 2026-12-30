#!/usr/bin/env bash
set -euo pipefail

root=${1:?Usage: check-rootfs.sh ROOTFS}
trap 'echo "Rootfs check failed: $BASH_COMMAND" >&2' ERR

fail() {
    echo "$*" >&2
    exit 1
}

in_root() {
    sudo chroot "$root" "$@"
}

echo "Checking architecture and packages from mkosi.conf"
[[ $(in_root uname -m) == aarch64 ]]
packages=()
while IFS= read -r line || [[ -n $line ]]; do
    [[ $line =~ ^[[:space:]]*Packages[[:space:]]*=(.*)$ ]] || continue
    read -ra targets <<< "${BASH_REMATCH[1]}"
    packages+=("${targets[@]##*/}")
done < mkosi.conf
(( ${#packages[@]} )) || fail "No packages declared in mkosi.conf"
in_root pacman -Q "${packages[@]}"

echo "Checking Y900 board configuration"
in_root pacman -Qk y900-board-config
grep -Fx 'lenovo-tb522fu' "$root/etc/tb522fu/board"

echo "Checking post-install packages"
in_root pacman -Q linux-y900 y900-bootimg
in_root pacman -Qdq | grep -Fx fakeroot

echo "Checking wheel sudo policy"
in_root env LC_ALL=C visudo -c | grep -F '/etc/sudoers.d/10-wheel: parsed OK'

echo "Checking firmware sources and vendor tools"
sudo cmp firmware-manifest.tsv "$root/root/firmware-manifest.tsv"
for file in PKGBUILD firmware.py README.md tests/test_firmware.py; do
    sudo cmp "linux-firmware-y900/$file" "$root/root/linux-firmware-y900/$file"
done
for tool in /usr/bin/lpunpack /root/y900-mount-vendor; do
    in_root test -x "$tool" || fail "Missing or not executable: $tool"
done
in_root sh -n /root/y900-mount-vendor

echo "Checking kernel and boot hooks"
for file in /boot/Image /usr/share/libalpm/hooks/{05,95}-y900-bootimg.hook; do
    [[ -s $root$file ]] || fail "Missing or empty: $file"
done

echo "Checking enabled services"
for unit in NetworkManager.service sshd.service serial-getty@ttyGS0.service; do
    if ! state=$(sudo systemctl --root="$root" is-enabled "$unit") || [[ $state != enabled ]]; then
        fail "$unit: expected enabled, got ${state:-unknown}"
    fi
done
