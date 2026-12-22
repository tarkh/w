#!/usr/bin/env bash
# ai-voice bundle — PER-USER teardown, the declared inverse of setup-user.sh. Run
# by `w-pack remove` (for every account that had the layer) and by
# `w-pack unsetup ai-voice`, with:
#   BUNDLE_NAME  BUNDLE_DIR  PACK_USER  PACK_HOME  PACK_AS_ROOT (1|0)  PACK_PACKAGES
#
# Group membership is NOT taken back: `w-ai` is shared by every AI pack, and only
# the store's owner may decide an account leaves it. The voice settings
# (~/.config/w/voice.conf) are the user's own and stay. Idempotent. See
# pack-ai-voice.md.

set -uo pipefail   # NOT -e: keep going on non-fatal steps

info() { echo -e "  \033[1;35m->\033[0m $*"; }

info "ai-voice user teardown complete for ${PACK_USER:?} (settings in ~/.config/w/voice.conf kept)."
exit 0
