#!/usr/bin/env bats
# ai-models.bats — rootfs/usr/lib/w/w-ai-models-lib.sh: the shared model store
# contract (pack-comfyui.md §Shared store). Runs unprivileged: the caller's own
# primary group stands in for w-ai, the caller itself for the service account.

load helpers

setup() {
  W_AIM_GROUP="$(id -gn)"
  source "$REPO/rootfs/usr/lib/w/w-ai-models-lib.sh"
  S="$BATS_TEST_TMPDIR/store"
  mkdir -p "$S"
  chmod 2775 "$S"
}

@test "layout: class folders + hf + extras, setgid and group-writable" {
  w_aim_layout "$S" invokeai
  for d in checkpoints loras inpaint hf invokeai; do
    [[ "$(stat -c %a "$S/$d")" == 2775 ]]
  done
}

@test "repair: a run-time folder (umask 022) and a mkstemp file become group-writable" {
  ( umask 022; mkdir -p "$S/SEEDVR2/sub"; chmod 0755 "$S/SEEDVR2" "$S/SEEDVR2/sub"; : > "$S/SEEDVR2/w.safetensors" )
  : > "$S/lora.safetensors"; chmod 0600 "$S/lora.safetensors"
  w_aim_repair "$S"
  [[ "$(stat -c %a "$S/SEEDVR2")" == 2775 ]]
  [[ "$(stat -c %a "$S/SEEDVR2/sub")" == 2775 ]]
  [[ "$(stat -c %a "$S/SEEDVR2/w.safetensors")" == 664 ]]
  [[ "$(stat -c %a "$S/lora.safetensors")" == 660 ]]
}

@test "repair: ollama's private tree and the HF secrets are left alone" {
  mkdir -p "$S/ollama/blobs" "$S/hf"
  chmod 0755 "$S/ollama" "$S/ollama/blobs"
  : > "$S/hf/token"; chmod 0600 "$S/hf/token"
  local before; before="$(stat -c %a "$S/ollama/blobs")"
  w_aim_repair "$S"
  [[ "$(stat -c %a "$S/ollama/blobs")" == "$before" ]]
  [[ "$(stat -c %a "$S/hf/token")" == 600 ]]
}

@test "repair: default ACL makes later umask-022 creations group-writable" {
  setfacl -d -m u::rwx "$S" 2>/dev/null || skip "no POSIX ACLs on $BATS_TEST_TMPDIR"
  mkdir "$S/audio"
  w_aim_repair "$S"
  ( umask 022; mkdir "$S/audio/flashsr"; : > "$S/audio/flashsr/m.bin" )
  [[ "$(stat -c %a "$S/audio/flashsr")" == 2775 ]]
  [[ "$(stat -c %a "$S/audio/flashsr/m.bin")" == 664 ]]
}

@test "repair: a clean store reports nothing" {
  w_aim_layout "$S"
  run w_aim_repair "$S"
  [[ "$output" != *fixed* ]]
}

@test "token: the account's own shared token moves to its private folder, 0600" {
  mkdir -p "$S/hf"
  echo hf_x > "$S/hf/token"; echo '[x]' > "$S/hf/stored_tokens"
  w_aim_token_home "$S" "$(id -un)" "$BATS_TEST_TMPDIR/home/.cache/huggingface"
  [[ ! -e "$S/hf/token" && ! -e "$S/hf/stored_tokens" ]]
  [[ "$(cat "$BATS_TEST_TMPDIR/home/.cache/huggingface/token")" == hf_x ]]
  [[ "$(stat -c %a "$BATS_TEST_TMPDIR/home/.cache/huggingface")" == 700 ]]
  [[ "$(stat -c %a "$BATS_TEST_TMPDIR/home/.cache/huggingface/token")" == 600 ]]
}

@test "token: an existing private token is never overwritten by the shared one" {
  mkdir -p "$S/hf" "$BATS_TEST_TMPDIR/tok"
  echo old > "$S/hf/token"; echo mine > "$BATS_TEST_TMPDIR/tok/token"
  w_aim_token_home "$S" "$(id -un)" "$BATS_TEST_TMPDIR/tok"
  [[ "$(cat "$BATS_TEST_TMPDIR/tok/token")" == mine ]]
  [[ -e "$S/hf/token" ]]
}
