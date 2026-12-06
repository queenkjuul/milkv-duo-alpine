#! /bin/sh
set -e

BOARD=duo256m

SERIES=v3.23
RELEASE=3.23.4
DEFAULT_HNAME=milkv-$BOARD
DEFAULT_PASSWORD=milkv
OVERDRIVE=.od

ROOTFS_SRC="https://dl-cdn.alpinelinux.org/alpine/$SERIES/releases/riscv64/alpine-minirootfs-$RELEASE-riscv64.tar.gz"

PACKAGES="$PACKAGES u-boot-tools chrony dtc eudev udev-init-scripts \
    haveged openssh linux-firmware-none linux-sophgo@testing \
    bluez nano"

FLAG=$1

if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
    cat <<EOF
build.sh - create an Ubuntu image for Milk-V Duo boards

    build.sh [-c | --custom] [-h | --help]

    -h | --help     show this help
    -c | --custom   prompt for settings

default hostname is "$DEFAULT_HNAME" and default root password is "$DEFAULT_PASSWORD"
CPU overdrive is enabled by default (1050MHz vs 850MHz vendor default)
EOF
    exit
fi

if [ "$1" = "--custom" ] || [ "$1" = "-c" ]; then
    [ -z "$HNAME" ] && read -rp "hostname (optional, default: $DEFAULT_HNAME): " HNAME
    [ -z "$PASSWORD" ] && { read -rsp "root password (optional, default: $DEFAULT_PASSWORD): " PASSWORD; echo; }
    read -rp 'enable CPU overdrive? y = 1050MHz, n = 850MHz (y/n): ' OD
    [ "$OD" = "n" ] && OVERDRIVE=""
fi

[ -z "$HNAME" ] && HNAME=$DEFAULT_HNAME
[ -z "$PASSWORD" ] && PASSWORD=$DEFAULT_PASSWORD

if [ "$PASSWORD" = "$DEFAULT_PASSWORD" ]; then
    DISPLAY_PASSWORD="Default ($DEFAULT_PASSWORD)"
else
    DISPLAY_PASSWORD="Changed by user"
fi

PASSWORD=$(echo -n "$PASSWORD" | openssl passwd -6 -stdin)

[ "$OVERDRIVE" = ".od" ] && DISPLAY_OD="Enabled (1050MHz)" || DISPLAY_OD="Disabled (850MHz)"

cat <<EOF
==== Alpine for Milk-V Duo Boards ====
Selected Configuration:
    Board:          $BOARD
    Series:         $SERIES
    Release:        $RELEASE
    rootfs Source:  $ROOTFS_SRC
    Hostname:       $HNAME
    Password:       $DISPLAY_PASSWORD
    CPU Overdrive:  $DISPLAY_OD
======================================
EOF

echo "Creating working directories"
rm -rf rootfs
mkdir -p rootfs/etc/apk
[ -d ./images ] || mkdir images

echo -n "Fetching Alpine $RELEASE rootfs..."
curl -sL "$ROOTFS_SRC" | tar --numeric-owner -pxz -C ./rootfs
echo "OK."

echo "Setting up target root filesystem..."
cp scripts/second-stage.sh rootfs/second-stage.sh
cp -r overlay/. rootfs/
apk update
apk add -p ./rootfs --initdb -U --arch riscv64 --allow-untrusted \
    alpine-base $PACKAGES
chroot rootfs /second-stage.sh

echo "Setting root password"
sed -i "s|^root:[^:]*:|root:$PASSWORD:|" ./rootfs/etc/shadow

echo -n "Installing Bootloader..."
cp rootfs/boot/boot.sd-* images/boot.sd
cp milkv-bootloader/$BOARD/fip.bin$OVERDRIVE images/fip.bin
echo "OK."

echo "Setting Hostname to $HNAME"
echo "$HNAME" > rootfs/etc/hostname

echo "Generating SD Card Image..."
dd if=/dev/zero of=images/swap.img bs=1M count=256
mkswap images/swap.img
fakeroot genimage --rootpath ./rootfs --config ./genimage.cfg --inputpath ./images
mv images/alpine-milkv.img images/alpine-milkv-$RELEASE-$BOARD.img
echo "SD card image generated at ./images/alpine-milkv-$RELEASE-$BOARD.img"