#!/usr/bin/env bash
# ai-voice bundle — MACHINE layer teardown, the declared inverse of setup.sh. Run
# by `w-pack remove` as root with:
#   BUNDLE_NAME  BUNDLE_DIR  PACK_PACKAGES (1|0)
#
# setup.sh may install ggml-vulkan outside pkgs.txt (as a dependency); with
# --packages it goes too, but only while it is an orphan — another engine on the
# machine may be using it. The models stay: they are data in the shared store.
#
# Idempotent; best-effort. See pack-ai-voice.md.

set -uo pipefail   # NOT -e: an already-absent piece must not abort the rest

info() { echo -e "  \033[1;35m->\033[0m $*"; }
warn() { echo -e "  \033[1;33mWARN:\033[0m $*" >&2; }

source /usr/lib/w/w-conf-lib.sh
wconf_load ai-models
STORE="$(wconf_get ai-models DIR /var/lib/w/ai-models)/whisper"

# Running per-account servers hold the model open — stop them in every session.
for uid in $(loginctl list-users --no-legend 2>/dev/null | awk '{print $1}'); do
  runuser -u "$(id -nu "$uid")" -- env XDG_RUNTIME_DIR="/run/user/$uid" \
    systemctl --user stop w-whisper.service 2>/dev/null || true
done
pkill -x whisper-server 2>/dev/null || true   # a session's private server (no unit)

if pacman -Qq ggml-vulkan &>/dev/null; then
  if [[ "${PACK_PACKAGES:-0}" == 1 ]]; then
    # Removing whisper-cpp just now may have orphaned it; anything else using it
    # keeps it a dependency and `pacman -Qdtq` stays silent.
    if grep -qx ggml-vulkan < <(pacman -Qdtq 2>/dev/null); then
      info "Removing ggml-vulkan (installed by this bundle's setup as a dependency)..."
      pacman -Rns --noconfirm ggml-vulkan || warn "could not remove ggml-vulkan"
    fi
  else
    info "Left installed: ggml-vulkan — included with --packages, or: sudo pacman -Rns ggml-vulkan"
  fi
fi

if [[ -d "$STORE" ]]; then
  info "Kept: $STORE ($(du -sh "$STORE" 2>/dev/null | cut -f1)) — downloaded models, W never deletes them."
  info "  To reclaim the space: sudo rm -rf $STORE"
fi
info "ai-voice machine teardown complete."
exit 0
