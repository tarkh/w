#!/usr/bin/env bats
# aurbuild.bats — install/lib/aurbuild.sh: the network retry around makepkg.
#
# The live failure (Gradle Plugin Portal unreachable mid-build) cannot be staged
# honestly, but the decision can: canned makepkg output in, retry-or-not out.
# `_wa_run` and `sleep` are shadowed; each scripted attempt prints one line of
# output and exits with its code.

load helpers

setup() {
  source "$REPO/scripts/install/lib/aurbuild.sh"
  DIR="$BATS_TEST_TMPDIR/pkg"; mkdir -p "$DIR"
  CALLS="$BATS_TEST_TMPDIR/calls"; : > "$CALLS"
  sleep() { :; }
  # SCRIPT: one "<rc>:<output>" per attempt, consumed in order.
  _wa_run() {
    echo "$*" >> "$CALLS"
    local step; step="${SCRIPT[$(( $(wc -l < "$CALLS") - 1 ))]}"
    echo "${step#*:}"; return "${step%%:*}"
  }
}

GRADLE_NET="  - Plugin Repositories (could not resolve plugin artifact 'org.graalvm.buildtools.native:org.graalvm.buildtools.native.gradle.plugin:1.1.18')"

@test "a Gradle plugin-portal failure is retried and the retry's success is returned" {
  SCRIPT=("1:$GRADLE_NET" "0:==> Finished making")
  run _wa_makepkg "$DIR" "" --noconfirm
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$CALLS")" -eq 2 ]
  grep -q 'makepkg --noconfirm' "$CALLS"
}

@test "a non-network build failure is returned at once, not retried" {
  SCRIPT=("4:error: cannot find symbol" "0:unreachable")
  run _wa_makepkg "$DIR" ""
  [ "$status" -eq 4 ]
  [ "$(wc -l < "$CALLS")" -eq 1 ]
}

@test "a stubborn network failure stops after W_AUR_TRIES with makepkg's status" {
  W_AUR_TRIES=2
  SCRIPT=("1:$GRADLE_NET" "1:$GRADLE_NET" "0:unreachable")
  run _wa_makepkg "$DIR" ""
  [ "$status" -eq 1 ]
  [ "$(wc -l < "$CALLS")" -eq 2 ]
}

@test "a vendored package builds from packages/vendor, never from an AUR clone" {
  W_VENDOR_DIR="$BATS_TEST_TMPDIR/vendor"; mkdir -p "$W_VENDOR_DIR/demo" "$BATS_TEST_TMPDIR/work" "$BATS_TEST_TMPDIR/out"
  printf 'pkgver=1.0\npkgrel=2\n' > "$W_VENDOR_DIR/demo/PKGBUILD"
  w_aur_clone() { echo "clone $*" >> "$CALLS"; return 1; }
  _wa_makepkg() { [ -f "$1/PKGBUILD" ] && : > "$1/demo-1.0-2-x86_64.pkg.tar.zst"; }
  run _wa_one demo "$BATS_TEST_TMPDIR/work" "$BATS_TEST_TMPDIR/out" ""
  [ "$status" -eq 0 ]
  ! grep -q '^clone' "$CALLS"
  [ -f "$BATS_TEST_TMPDIR/out/demo-1.0-2-x86_64.pkg.tar.zst" ]
}

@test "w_vendor_version reads pkgver-pkgrel of the vendored shim" {
  run w_vendor_version shim-signed
  [ "$status" -eq 0 ]
  [[ "$output" =~ ^[0-9.]+\+fedora\+[0-9.]+-[0-9]+$ ]]
}
