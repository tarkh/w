#!/usr/bin/env bash
# ai-voice bundle — PER-USER layer. Run by `w-pack install` (for the installing
# account) and by `w-pack setup ai-voice` (for whoever asks, without root), with:
#   BUNDLE_NAME  BUNDLE_DIR  PACK_USER  PACK_HOME  PACK_AS_ROOT (1|0)
#
# Membership in `w-ai` is what lets this account download the second model into
# the shared store (`w-voice model pull`). Recognition itself only READS the
# store, so it works before the next login too. Idempotent. See pack-ai-voice.md.

set -uo pipefail   # NOT -e: keep going on non-fatal steps

info() { echo -e "  \033[1;35m->\033[0m $*"; }
warn() { echo -e "  \033[1;33mWARN:\033[0m $*" >&2; }

USER_NAME="${PACK_USER:?}"
AS_ROOT="${PACK_AS_ROOT:-0}"

if grep -qx w-ai < <(id -nG "$USER_NAME" | tr ' ' '\n'); then
  info "$USER_NAME is already in group 'w-ai'."
elif [[ "$AS_ROOT" == 1 ]]; then
  usermod -aG w-ai "$USER_NAME" >/dev/null 2>&1 \
    && info "$USER_NAME added to group 'w-ai' (model downloads from the next login)." \
    || warn "usermod -aG w-ai $USER_NAME failed."
else
  # Editing /etc/group is root's call: say exactly what to ask for.
  warn "$USER_NAME is not in group 'w-ai' — downloading a second model needs it:"
  warn "    sudo usermod -aG w-ai $USER_NAME   (then log in again)"
fi

# A refresh may have replaced w-whisper.service under a running user manager.
if [[ "$AS_ROOT" == 1 ]]; then
  systemctl --user --machine="$USER_NAME@.host" daemon-reload >/dev/null 2>&1 || true
else
  systemctl --user daemon-reload >/dev/null 2>&1 || true
fi

info "ai-voice user setup complete for $USER_NAME."
exit 0
