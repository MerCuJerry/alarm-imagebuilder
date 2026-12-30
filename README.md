# Arch Linux ARM rootfs builder for the Y900's first boot

I haven't added `linux-y900` to `tb522fu` yet, so for now I'm including my local copy of the package in the root of this repo.

## Downloading the image

Download `alarm-image-aarch64` from Actions, unpack the artifact and run these commands in the extracted directory. Use the tarball in `alarm-rootfs-aarch64` if you prefer to create the filesystem yourself.

```sh
sha256sum -c SHA256SUMS
zstd -d arch.img.zst
```

`arch.img` is a raw ext4 partition image labeled `arch`. Its size depends on the contents, starting at 2 GiB. Writing it to `userdata` overwrites existing data. Back up first and calculate the write length from the actual image size instead of using the upstream 32 GiB sector count.

## First boot and firmware packaging

Follow the [y900-porting first boot guide](https://github.com/KIDult2226/y900-porting/blob/main/docs/REPRODUCE.md#27-首启串口登录扩满-userdata). Log in as `root` with the temporary password `arch`, change it immediately and check the root filesystem.

```sh
passwd
findmnt -no SOURCE,FSTYPE /
df -hT /
```

If you flashed a smaller ext4 image to the entire `userdata` partition, grow it to fill the partition. Skip this if you extracted the rootfs onto a filesystem that already fills it.

```sh
dev=$(findmnt -nro MAJ:MIN /)
if [ "$(findmnt -nro FSTYPE /)" = ext4 ] &&
    grep -qx 'PARTNAME=userdata' "/sys/dev/block/$dev/uevent"; then
    resize2fs "/dev/block/$dev" && df -hT /
fi
```

The firmware script fetches its manifest online by default. NetworkManager is enabled. If Wi-Fi is available, connect as shown below. Otherwise use Ethernet.

```sh
nmcli device wifi list
nmcli --ask device wifi connect "YOUR_SSID"
```

As root, create a personal account. The example uses UID `1001` for compatibility with upstream Gaze. Check that it is free first. Since `makepkg` refuses to run as root, copy the sources to the new user’s home directory.

```sh
useradd -m -u 1001 -G wheel,video,render,input,audio -s /bin/bash y900 &&
    passwd y900 &&
    cp -R /root/linux-firmware-y900 /home/y900/ &&
    chown -R y900: /home/y900/linux-firmware-y900
```

Select `a` or `b` according to the Android slot. Mount vendor as root, then switch to the personal account.

```sh
/root/y900-mount-vendor a && su - y900
```

Build the firmware package in the user shell.

```sh
cd ~/linux-firmware-y900 && VENDOR_DIR=/mnt/vendor makepkg
```

After packaging, exit the user shell and unmount Bluetooth, modem and vendor as root.

```sh
/root/y900-mount-vendor umount
```

## Building the rootfs locally

CI checks out the firmware packaging sources separately. For local builds, fetch the same revision from the project root first.

```sh
git clone https://github.com/MerCuJerry/linux-firmware-y900.git
git -C linux-firmware-y900 switch --detach c94dc98f6f934559ba54b777ee05a196c78feee9
```
