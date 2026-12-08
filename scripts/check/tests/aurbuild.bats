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
