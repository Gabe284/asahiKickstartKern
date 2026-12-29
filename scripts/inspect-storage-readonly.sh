#!/usr/bin/env bash
# Read-only inventory of local storage devices. This script never mounts, formats,
# repartitions, fscks, writes test patterns, or changes any block device.
set -u

echo "========== STORAGE INVENTORY (READ ONLY) =========="
lsblk -e7 -o NAME,PATH,TYPE,SIZE,MODEL,SERIAL,TRAN,FSTYPE,LABEL,UUID,MOUNTPOINTS

for disk in /dev/sda; do
  [[ -b "$disk" ]] || continue
  echo
  echo "========== DEVICE: $disk =========="
  sudo udevadm info --query=property --name="$disk" 2>/dev/null | \
    grep -E '^(ID_MODEL=|ID_SERIAL=|ID_SERIAL_SHORT=|ID_BUS=|ID_PATH=|ID_VENDOR=)' || true
  echo "-- Device and partition filesystem signatures --"
  while IFS= read -r node; do
    echo "[$node]"
    sudo blkid -p "$node" 2>&1 || true
    findmnt -rn -S "$node" -o SOURCE,TARGET,FSTYPE,OPTIONS 2>/dev/null || true
  done < <(lsblk -nrpo NAME "$disk")
  echo "-- SMART health (read-only query, if smartmontools is installed) --"
  if command -v smartctl >/dev/null 2>&1; then
    sudo smartctl -x "$disk" 2>&1 || true
  else
    echo "smartctl is not installed; no package was installed by this script."
  fi
done

echo
echo "========== RECENT STORAGE / USB KERNEL MESSAGES =========="
sudo dmesg -T 2>/dev/null | \
  grep -Ei 'sda|sdb|usb|uas|I/O error|reset|capacity' | tail -100 || true

echo
echo "READ-ONLY INSPECTION COMPLETE."
echo "No filesystem check, mount, write test, formatting, partitioning or device modification was performed."
echo "The 1 TB USB SD-card device (/dev/sdb) is backup-only; this script did not query it."
