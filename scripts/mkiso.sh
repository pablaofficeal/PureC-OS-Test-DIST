#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
parent=$1
stage=$2
work=$3
iso=$4
# Ядро и модули дистр собирает в свой bin/, а не в bin/ ядра.
bin=${BIN_DIR:-$here/bin}
efi=BOOTX64.EFI

limine_share=""
for c in /usr/share/limine /tmp/limine-pkg/usr/share/limine; do
	[ -f "$c/limine-bios-cd.bin" ] && { limine_share=$c; break; }
done
limine_bin=""
for c in /usr/bin/limine /tmp/limine-pkg/usr/bin/limine; do
	[ -x "$c" ] && { limine_bin=$c; break; }
done
[ -n "$limine_share" ] && [ -n "$limine_bin" ] || { echo "limine not found" >&2; exit 1; }

root=$work/iso_root
staged=$work/staged
rm -rf "$root" "$staged"
mkdir -p "$root/boot/limine" "$root/EFI/BOOT" "$root/bin/program" "$root/lib/modules" "$root/lib/firmware" "$staged"

python3 "$here/scripts/gen_assets.py" --root "$parent" --bin "$bin" --iso "$root" --staged "$staged" \
	--modules "$bin/modules" --stage "$stage" --overlay "$here/profile/overlay" --compact

cp "$bin/kernel/kernel-limine.elf" "$root/boot/kernel.elf"
cp "$bin/kernel/kernel-fallback.elf" "$root/boot/kernel-fallback.elf"
[ -f "$bin/kernel/kernel.map" ] && cp "$bin/kernel/kernel.map" "$root/boot/kernel.map"
kver=$(sed -n "s/^KERNEL_VERSION=//p" "$parent/src/kernel/kconfig")
mkdir -p "$root/lib/modules/$kver"
[ -d "$bin/modules" ] && cp "$bin/modules/"*.so "$root/lib/modules/$kver/" 2>/dev/null || true
for f in "$bin/modules/"*.elf "$bin/modules/"*.ko; do
	if [ -f "$f" ]; then cp "$f" "$root/lib/modules/"; fi
done
cp "$limine_share/$efi" "$root/EFI/BOOT/$efi"
sh "$here/scripts/make_esp_image.sh" "$root" "$root/boot/esp.img"
efi_shell=/usr/share/edk2-shell/x64/Shell_Full.efi
if [ -f "$efi_shell" ]; then
	mkdir -p "$root/EFI/tools"
	cp "$efi_shell" "$root/EFI/tools/shell.efi"
	printf '\n/UEFI Shell (UEFI only)\n    protocol: efi\n    path: boot():/EFI/tools/shell.efi\n' >> "$staged/limine.conf"
else
	echo "mkiso: $efi_shell not found, UEFI Shell entry skipped (pacman -S edk2-shell)" >&2
fi
cp "$staged/limine.conf" "$root/boot/limine/limine.conf"
cp "$staged/limine.conf" "$root/limine.conf"
cp "$limine_share/limine-bios.sys" "$limine_share/limine-bios-cd.bin" "$limine_share/limine-uefi-cd.bin" "$root/boot/limine/"
[ -f "$limine_share/BOOTIA32.EFI" ] && cp "$limine_share/BOOTIA32.EFI" "$root/EFI/BOOT/" || true

mkdir -p "$(dirname "$iso")"
xorriso -as mkisofs \
	-b boot/limine/limine-bios-cd.bin -no-emul-boot -boot-load-size 4 -boot-info-table \
	--efi-boot boot/limine/limine-uefi-cd.bin -efi-boot-part --efi-boot-image \
	--protective-msdos-label "$root" -o "$iso"
"$limine_bin" bios-install "$iso"
echo "ISO created: $iso"
