#!/usr/bin/env bash
# ai-voice bundle — MACHINE layer. Run by `w-pack install`/`refresh` AFTER the
# packages and the managed config, always as root with:
#   BUNDLE_NAME  BUNDLE_DIR
#
# 1. the ggml GPU backend when the machine has a GPU (Vulkan — every vendor W
#    supports ships a Vulkan driver through mod_gpu, while ggml-cuda would drag in
#    the multi-GB CUDA toolkit for no gain on a speech model);
# 2. the whisper folder in the shared `ai-models` store, on its contract;
# 3. ONE model, the one that suits the machine: standard on a discrete-class GPU
#    vendor (AMD/NVIDIA), lite otherwise. The other is `w-voice model pull`.
#
# Idempotent; best-effort — a hiccup warns rather than aborting. See pack-ai-voice.md.

set -uo pipefail   # NOT -e: keep going on non-fatal steps

info() { echo -e "  \033[1;35m->\033[0m $*"; }
warn() { echo -e "  \033[1;33mWARN:\033[0m $*" >&2; }

# ── 1. GPU backend ───────────────────────────────────────────────────────────
GPU_LIB="${W_GPU_LIB:-/usr/lib/w/w-gpu-lib.sh}"
model=lite
if [[ -r "$GPU_LIB" ]]; then
  # shellcheck source=/dev/null
  source "$GPU_LIB"
  if [[ -n "$(w_gpu_vendors)" ]]; then
    if ! pacman -Qq ggml-vulkan &>/dev/null; then
      info "GPU found ($(w_gpu_vendors)) — installing the ggml Vulkan backend..."
      # --asdeps: nothing in pkgs.txt depends on it, so teardown sweeps it as an
      # orphan instead of leaving a stray explicit package behind.
      pacman -S --needed --noconfirm --asdeps ggml-vulkan || warn "pacman install of ggml-vulkan failed — recognition runs on the CPU."
    fi
    { w_gpu_has amd || w_gpu_has nvidia; } && model=standard
  fi
else
  warn "w-gpu-lib.sh missing — cannot detect a GPU, recognition runs on the CPU."
fi

# ── 2. The store: $DIR/whisper inside the shared `ai-models` store ───────────
source /usr/lib/w/w-conf-lib.sh
wconf_load ai-models
DIR="$(wconf_get ai-models DIR /var/lib/w/ai-models)"
DIR="${DIR%/}"
if [[ "$DIR" != /* || "$DIR" =~ [[:space:]] ]]; then
  warn "ai-models.DIR '$DIR' is not a clean absolute path — using /var/lib/w/ai-models."
  DIR=/var/lib/w/ai-models
fi
systemd-sysusers /usr/lib/sysusers.d/w-ai-voice.conf 2>/dev/null \
  || warn "systemd-sysusers failed — the w-ai group may not exist."

# Created the way every AI pack creates it: a nested subvolume (out of root
# snapshots — gigabytes of re-downloadable weights) when absent or empty.
if [[ ! -e "$DIR" ]] || [[ -z "$(ls -A "$DIR" 2>/dev/null)" ]]; then
  mkdir -p "${DIR%/*}"
  rmdir "$DIR" 2>/dev/null || true
  btrfs subvolume create "$DIR" >/dev/null 2>&1 && info "Created nested subvolume $DIR (excluded from root snapshots)."
  install -d -o root -g w-ai -m 2775 "$DIR" 2>/dev/null || install -d -m 2775 "$DIR"
fi
if [[ -r /usr/lib/w/w-ai-models-lib.sh ]]; then
  # shellcheck source=/dev/null
  source /usr/lib/w/w-ai-models-lib.sh
  install -d -g w-ai -m 2775 "$DIR/whisper" 2>/dev/null || warn "could not create $DIR/whisper"
  w_aim_repair "$DIR"
else
  install -d -g w-ai -m 2775 "$DIR/whisper" 2>/dev/null || warn "could not create $DIR/whisper"
fi

# ── 3. The default model ─────────────────────────────────────────────────────
# Root writes into the group store, so the first model never waits for the
# account's new group membership (that applies at its next login). Offline is a
# warning with the retry command, never a failed bundle.
if [[ -n "$(find "$DIR/whisper" -maxdepth 1 -name 'ggml-*.bin' -print -quit 2>/dev/null)" ]]; then
  info "A whisper model is already in $DIR/whisper — not downloading another."
else
  info "Downloading the $model speech model into $DIR/whisper..."
  if w-voice model pull "$model"; then
    chgrp w-ai "$DIR/whisper/"ggml-*.bin 2>/dev/null || true
  else
    warn "model download failed (offline?). Retry later: w-voice model pull $model"
  fi
fi

info "ai-voice machine setup complete — the microphone appears in the Super+W palette."
exit 0
