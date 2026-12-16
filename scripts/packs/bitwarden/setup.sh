#!/usr/bin/env bash
# bitwarden bundle — MACHINE layer. Run by `w-pack install`/`refresh`, with:
#   BUNDLE_NAME  BUNDLE_DIR
#
# The polkit action biometric unlock needs is already on disk by the time this
# runs (manifest: w-bitwarden.policy). What is left is the file the app wrote on
# installs that predate it: its own setup drops com.bitwarden.Bitwarden.policy
# via pkexec, owned by no package. Harmless today (same action, polkit takes
# either), but should the `bitwarden` package ever ship that path, pacman would
# refuse the whole -Syu on "exists in filesystem". Retired only when unowned AND
# byte-identical to W's copy — anything else is someone's deliberate file.
#
# Idempotent; best-effort. See pack-bitwarden.md.

set -uo pipefail   # NOT -e: keep going on non-fatal steps

info() { echo -e "  \033[1;35m->\033[0m $*"; }
warn() { echo -e "  \033[1;33mWARN:\033[0m $*" >&2; }

legacy=/usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy
ours="$BUNDLE_DIR/config/root/usr/share/polkit-1/actions/w-bitwarden.policy"

if [[ -f "$legacy" ]] && ! pacman -Qqo "$legacy" &>/dev/null; then
  if cmp -s "$legacy" "$ours"; then
    rm -f "$legacy" && info "Removed $legacy (written by the app's own setup; W ships the action now)."
  else
    warn "$legacy is owned by no package and differs from W's copy — left in place."
    warn "  If a 'bitwarden' update ever fails on it with 'exists in filesystem', delete it."
  fi
fi

info "bitwarden machine setup complete."
exit 0
