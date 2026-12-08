#!/usr/bin/env bash
# invokeai bundle — PER-USER teardown, the declared inverse of setup-user.sh. Run
# by `w-pack remove` (for every account that had the layer) and by
# `w-pack unsetup invokeai` (for whoever asks, without root), with:
#   BUNDLE_NAME  BUNDLE_DIR  PACK_USER  PACK_HOME  PACK_AS_ROOT (1|0)  PACK_PACKAGES
#
# Removes the account from the `w-ai` group — the only per-user thing setup-user.sh
# did. Removing a user from a group is root's call (gpasswd edits /etc/group), so
# an account catching itself up without root gets the exact command to ask for.
# Group membership applies at the next login, so a logged-in session keeps it
# until logout.
#
# Data is never touched — the shared model store and the engine tree live under
# /var/lib/w (root-owned, machine-level), not in the user's home, so there is
# nothing per-user to leave behind. The group itself stays with the bundle's
# sysusers fragment (removed only when the whole pack goes, by w-pack).
#
# Idempotent; best-effort. See pack-invokeai.md.

set -uo pipefail   # NOT -e: keep going on non-fatal steps

info() { echo -e "  \033[1;35m->\033[0m $*"; }
warn() { echo -e "  \033[1;33mWARN:\033[0m $*" >&2; }

USER_NAME="${PACK_USER:?}"
AS_ROOT="${PACK_AS_ROOT:-0}"

# ── 0. Is `w-ai` still another engine's? ──────────────────────────────────────
# The group is shared by every AI-engine pack (comfyui, invokeai), each declaring
# it in its own sysusers fragment. While another engine's fragment is installed,
# the membership still serves that engine — dropping it would lock the account
# out of the store and the other engine's output. This pack's own fragment is
# still present here (w-pack removes manifest rows after the teardown scripts).
other="$(grep -l '^g w-ai' /usr/lib/sysusers.d/w-*.conf 2>/dev/null \
  | grep -v "/w-invokeai\.conf$" | head -1)"
if [[ -n "$other" ]]; then
  other="${other##*/w-}"
  info "group 'w-ai' is still used by the ${other%.conf} pack — keeping $USER_NAME in it."
  exit 0
fi

# ── 1. Remove from group `w-ai` ───────────────────────────────────────────────
# The counterpart of `usermod -aG w-ai`. Best-effort: if the account is not in
# the group (already removed, or never added), gpasswd reports it and we move on.
info "Removing $USER_NAME from group 'w-ai'..."
if [[ "$AS_ROOT" == 1 ]]; then
  if gpasswd -d "$USER_NAME" w-ai >/dev/null 2>&1; then
    info "$USER_NAME removed from group 'w-ai'."
  else
    info "$USER_NAME is not in group 'w-ai' — nothing to do."
  fi
else
  # Removing a user from a group is root's call (it edits /etc/group). An account
  # acting for itself without root gets the exact command to ask for.
  if grep -qx w-ai < <(id -nG "$USER_NAME" | tr ' ' '\n'); then
    warn "$USER_NAME is in group 'w-ai'. Only an administrator can remove it:"
    warn "    sudo gpasswd -d $USER_NAME w-ai"
    warn "  Membership applies at the next login. Then re-run: w-pack unsetup invokeai"
  else
    info "$USER_NAME is not in group 'w-ai' — nothing to do."
  fi
fi

info "invokeai user teardown complete for $USER_NAME."
info "  Group membership applies at the next login."
exit 0