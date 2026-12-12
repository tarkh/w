#!/usr/bin/env bats
# bootloader-guard.bats — a live `--limine` / `--grub` never switches bootloaders, and
# `--plymouth` touches GRUB (cmdline, grub.cfg) only on a GRUB machine.
#
# w-sync routes a change to modules/limine.sh (or the vendored shim) to `--limine`
# on every edge machine, and one to modules/grub.sh to `--grub`. Only the Limine
# path's marker, /etc/default/limine (seam: W_LIMINE_DEFAULT), may decide whether a
# module acts; the install context (MNT set) is never gated. The package managers
# are stubs that record a call — any call past the guard is the failure.

load helpers

setup() {
  bin="$BATS_TEST_TMPDIR/bin"; mkdir -p "$bin"; PATH="$bin:$PATH"
  CALLS="$BATS_TEST_TMPDIR/calls"; : > "$CALLS"
  for t in pacman grub-install grub-mkconfig; do
    printf '#!/bin/sh\necho "%s $*" >> "%s"\n' "$t" "$CALLS" > "$bin/$t"; chmod +x "$bin/$t"
  done
  w_pac() { echo "w_pac $*" >> "$CALLS"; }
  info() { echo "$*"; }
  export W_LIMINE_DEFAULT="$BATS_TEST_TMPDIR/default-limine"
  source "$REPO/scripts/install/modules/limine.sh"
  source "$REPO/scripts/install/modules/grub.sh"
}

@test "--limine on a GRUB machine (no /etc/default/limine) does nothing" {
  MNT="" run mod_limine
  [ "$status" -eq 0 ]
  [[ "$output" == *"Not a Limine system"* ]]
  [ ! -s "$CALLS" ]
}

@test "--grub on a Limine machine (/etc/default/limine present) does nothing" {
  : > "$W_LIMINE_DEFAULT"
  MNT="" run mod_grub
  [ "$status" -eq 0 ]
  [[ "$output" == *"Limine system"* ]]
  [ ! -s "$CALLS" ]
}

# Past the guard the module's first act is `w_pac -S limine …`; that stub ends the
# run there (exit 42), so nothing after it touches this machine.
@test "--limine on a Limine machine, and the installer (MNT set), go past the guard" {
  w_pac() { echo "w_pac $*" >> "$CALLS"; exit 42; }
  : > "$W_LIMINE_DEFAULT"
  MNT="" run mod_limine
  [ "$status" -eq 42 ]
  rm "$W_LIMINE_DEFAULT"
  MNT="$BATS_TEST_TMPDIR/mnt" run mod_limine
  [ "$status" -eq 42 ]
  [ "$(grep -c '^w_pac -S .*limine' "$CALLS")" -eq 2 ]
}

# apply.sh cannot be sourced (it dispatches at the bottom): lift the function.
lift_plymouth_grub() { eval "$(sed -n '/^plymouth_grub()/,/^}/p' "$REPO/scripts/apply.sh")"; }

@test "--plymouth on a Limine machine leaves GRUB's cmdline and grub.cfg alone" {
  lift_plymouth_grub
  : > "$W_LIMINE_DEFAULT"
  export W_GRUB_DEFAULT="$BATS_TEST_TMPDIR/default-grub"
  echo 'GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3"' > "$W_GRUB_DEFAULT"
  run plymouth_grub
  [ "$status" -eq 0 ]
  [ "$(cat "$W_GRUB_DEFAULT")" = 'GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3"' ]
  [ ! -s "$CALLS" ]
}

@test "--plymouth on a GRUB machine adds quiet splash once and regenerates grub.cfg" {
  lift_plymouth_grub
  export W_GRUB_DEFAULT="$BATS_TEST_TMPDIR/default-grub"
  echo 'GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3"' > "$W_GRUB_DEFAULT"
  run plymouth_grub
  [ "$status" -eq 0 ]
  run plymouth_grub
  [ "$(cat "$W_GRUB_DEFAULT")" = 'GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3 splash quiet"' ]
  [ "$(grep -c '^grub-mkconfig -o /boot/grub/grub.cfg' "$CALLS")" -eq 2 ]
}
