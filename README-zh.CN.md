# Y900 首次启动用 ArchlinuxARM rootfs 生成器

`linux-y900` 暂时还没放进 `tb522fu`，我先把本地的包随这个仓库一起传上来，就放在仓库根目录。

## 下载镜像

从 Actions 下载 `alarm-image-aarch64`，解开归档后在产物目录执行以下命令。需要自行创建文件系统时，可下载 `alarm-rootfs-aarch64` 中的 tar 包。

```sh
sha256sum -c SHA256SUMS
zstd -d arch.img.zst
```

`arch.img` 是卷标为 `arch` 的裸 ext4 分区镜像，按内容从 2 GiB 起动态分配。写入 `userdata` 会覆盖原数据，请先备份。按镜像实际大小计算写入长度，别照搬上游 32 GiB 的扇区数。

## 首次启动与固件打包

参考 [y900-porting 首启说明](https://github.com/KIDult2226/y900-porting/blob/main/docs/REPRODUCE.md#27-首启串口登录扩满-userdata)。用 `root` 和临时密码 `arch` 登录，先改密码，检查根分区。

```sh
passwd
findmnt -no SOURCE,FSTYPE /
df -hT /
```

若将较小的 ext4 镜像写入了整个 `userdata` 分区，可按需扩容。直接解压 rootfs 到已占满分区的文件系统时跳过。

```sh
dev=$(findmnt -nro MAJ:MIN /)
if [ "$(findmnt -nro FSTYPE /)" = ext4 ] &&
    grep -qx 'PARTNAME=userdata' "/sys/dev/block/$dev/uevent"; then
    resize2fs "/dev/block/$dev" && df -hT /
fi
```

以 root 创建个人用户。示例沿用上游 Gaze 的 UID `1001`，请先确认该 UID 空闲。`makepkg` 禁止以 root 运行，所以把源码复制到个人用户的家目录。

```sh
useradd -m -u 1001 -G wheel,video,render,input,audio -s /bin/bash y900 &&
    passwd y900 &&
    cp -R /root/linux-firmware-y900 /home/y900/ &&
    chown -R y900: /home/y900/linux-firmware-y900
```

按 Android 实际槽位选择 `a` 或 `b`。以 root 挂载 vendor，再切换到个人用户。

```sh
/root/y900-mount-vendor a && su - y900
```

在个人用户的 shell 里打包固件。

```sh
cd ~/linux-firmware-y900 && VENDOR_DIR=/mnt/vendor makepkg -sir --noconfirm
```

打包结束后退出个人用户 shell，以 root 依次卸载蓝牙、modem 和 vendor。

```sh
/root/y900-mount-vendor umount
```

固件脚本默认联网获取清单。NetworkManager 已预启用。有可用的 Wi-Fi 接口时执行以下命令，否则先接入有线网络。

```sh
nmcli device wifi list
nmcli --ask device wifi connect "YOUR_SSID"
```

## 本地生成 rootfs

CI 会单独检出固件打包源码。本地构建前，在仓库根目录准备同一版本。

```sh
git clone https://github.com/MerCuJerry/linux-firmware-y900.git
git -C linux-firmware-y900 switch --detach c94dc98f6f934559ba54b777ee05a196c78feee9
```
