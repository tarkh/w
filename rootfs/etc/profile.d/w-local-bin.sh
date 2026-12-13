# W Linux — ~/.local/bin on PATH for every login shell (managed by W).
#
# Per-user CLIs land there: `uv tool install` (ai-extra's ddgs/trafilatura), the
# AI hosts' own installers (claude/codex/opencode), `go install` (GOBIN, see
# w-go.sh). The graphical session already gets it from env-hyprland, but a TTY or
# SSH login never runs that file — so `w-ai` over SSH found no host binary and
# called itself unconfigured.
#
# /etc/profile.d rather than /etc/w/env.d: a login-shell variable reaches TTY and
# SSH shells and, via greetd's login shell → uwsm import, the graphical session
# too. env-hyprland's own copy of this block stays as the session's fallback; the
# guard makes the pair idempotent, so the session PATH is unchanged.
#
# Sourced by sh, bash and zsh (`emulate sh`) — POSIX only.
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
