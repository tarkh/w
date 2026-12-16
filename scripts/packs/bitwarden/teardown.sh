#!/usr/bin/env bash
# bitwarden bundle — MACHINE teardown, the declared inverse of setup.sh. Run by
# `w-pack remove`, with:
#   BUNDLE_NAME  BUNDLE_DIR  PACK_PACKAGES
#
# Nothing to undo: setup.sh only retires a stale file the app wrote, and W's own
# polkit action (a manifest row) is removed by w-pack right after this runs.
# Should the app stay installed, re-enabling biometrics re-runs its own setup.
#
# See pack-bitwarden.md.

echo -e "  \033[1;35m->\033[0m bitwarden machine teardown complete."
exit 0
