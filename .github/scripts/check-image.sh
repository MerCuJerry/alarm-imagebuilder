#!/usr/bin/env bash
set -euo pipefail

image=${1:?Usage: check-image.sh IMAGE ROOTFS}
root=${2:?Usage: check-image.sh IMAGE ROOTFS}
trap 'echo "Image check failed: $BASH_COMMAND" >&2' ERR

read_image_file() {
    debugfs -R "cat $1" "$image"
}

echo "Checking ext4 integrity and volume label"
e2fsck -fn "$image"
[[ $(blkid -p -s LABEL -o value "$image") == arch ]]

echo "Checking root identity and mount configuration"
marker=$(read_image_file /etc/y900-arch-root)
grep -Fx 'board=lenovo-tb522fu' <<< "$marker"
grep -Fx 'root=arch' <<< "$marker"
read_image_file /etc/fstab | grep -E '^LABEL=arch[[:space:]]+/[[:space:]]+ext4[[:space:]]'

echo "Comparing the kernel with the verified rootfs"
read_image_file /boot/Image | cmp - "$root/boot/Image"
