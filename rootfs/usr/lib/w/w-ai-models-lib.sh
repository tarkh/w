# w-ai-models-lib.sh — the `ai-models` store contract, one copy for every pack.
#
# The store ($DIR, ai-models.DIR) is shared by service accounts (comfyui,
# invokeai) and the humans in group w-ai, and the contract is "w-ai writes both
# ways". setgid alone never delivered that: everything created at RUN time took
# the creator's umask (022 → 2755, no group write), so a node's weight folder was
# closed to the user and a user's download closed to the node. Three seams fix it:
#
#   • default ACL (u::rwx,g::rwx,o::r-x) on every store directory — while a
#     parent carries a default ACL the kernel ignores the creator's umask, which
#     covers humans and tools the services' UMask= cannot reach;
#   • w_aim_repair — re-aligns what was already created (or moved in with `mv`,
#     which keeps the old modes) on every setup/refresh;
#   • w_aim_token_home — the HF token is per service, never in the shared HF_HOME
#     (huggingface_hub forces 0600 on the token and 0700 on its parent at every
#     login, and a token the reader cannot open fails even anonymous downloads).
#
# Exempt: $DIR/ollama (content-addressed, written only through Ollama's API; no
# other engine reads it — pack-ai-extra.md) and the stray secrets in $DIR/hf.
#
# Sourced by the packs' setup.sh as root. W_AIM_GROUP overrides the group for
# tests. Callers may define info/warn; plain fallbacks otherwise.

W_AIM_GROUP="${W_AIM_GROUP:-w-ai}"
# The class folders every engine resolves (ComfyUI folder_paths names); kept in
# step with w-invokeai-models, which registers exactly these.
W_AIM_CLASSES=(checkpoints diffusion_models loras vae clip clip_vision text_encoders
               controlnet embeddings upscale_models unet style_models video_models inpaint)
_W_AIM_ACL='u::rwx,g::rwx,o::r-x'

declare -F info >/dev/null || info() { echo "  -> $*"; }
declare -F warn >/dev/null || warn() { echo "  WARN: $*" >&2; }

# w_aim_layout <dir> [extra-subdir...] — canonical folders + hf/ (+ extras),
# owner root (as root), group w-ai, 2775. Ownership of existing folders is left.
w_aim_layout() {
  local d="${1%/}" s; shift
  for s in "${W_AIM_CLASSES[@]}" hf "$@"; do
    [[ -d "$d/$s" ]] && continue
    install -d -g "$W_AIM_GROUP" -m 2775 "$d/$s" 2>/dev/null || warn "could not create $d/$s"
  done
}

# w_aim_repair <dir> — bring every store entry to the contract: group w-ai,
# directories g+rwxs with the default ACL, files g+rw. Owners never change;
# symlinks are not followed. Prints what it fixed.
w_aim_repair() {
  local d="${1%/}" g="$W_AIM_GROUP" n=0 p
  local skip=( \( -path "$d/ollama" -o -path "$d/hf/token" -o -path "$d/hf/stored_tokens" \) -prune -o ! -type l )
  while IFS= read -r -d '' p; do
    chgrp "$g" "$p" 2>/dev/null && n=$((n + 1))
  done < <(find "$d" "${skip[@]}" ! -group "$g" -print0)
  while IFS= read -r -d '' p; do
    chmod g+rwxs "$p" 2>/dev/null && n=$((n + 1))
  done < <(find "$d" "${skip[@]}" -type d ! -perm -2070 -print0)
  while IFS= read -r -d '' p; do
    chmod g+rw "$p" 2>/dev/null && n=$((n + 1))
  done < <(find "$d" "${skip[@]}" -type f ! -perm -060 -print0)
  if setfacl -d -m "$_W_AIM_ACL" "$d" 2>/dev/null; then
    find "$d" "${skip[@]}" -type d -exec setfacl -d -m "$_W_AIM_ACL" {} + 2>/dev/null \
      || warn "could not set the default ACL on every folder under $d."
  else
    warn "$d does not take POSIX ACLs ($(findmnt -no FSTYPE --target "$d" 2>/dev/null)) — new files follow each writer's umask."
  fi
  (( n == 0 )) || info "Store contract: fixed $n group/mode deviation(s) under $d."
}

# w_aim_token_home <dir> <account> <token-dir> — the account's private HF token
# folder (0700). A token this account once wrote into the shared $DIR/hf moves
# there, keeping the login; anyone else's is left to its owner — no service reads
# $DIR/hf/token any more (HF_TOKEN_PATH points every unit at its own folder).
w_aim_token_home() {
  local src="${1%/}/hf" acct="$2" dst="$3" f
  install -d -m 0700 "$dst" 2>/dev/null && chown "$acct:" "$dst" 2>/dev/null \
    || { warn "could not prepare $dst for the $acct HF token."; return 0; }
  for f in token stored_tokens; do
    [[ -e "$src/$f" && "$(stat -c %U "$src/$f" 2>/dev/null)" == "$acct" ]] || continue
    if [[ -e "$dst/$f" ]]; then
      warn "$src/$f left in place: $dst/$f already exists (remove the stale shared copy by hand)."
    elif mv "$src/$f" "$dst/$f" && chmod 0600 "$dst/$f"; then
      info "Moved the $acct HF $f out of the shared store into $dst."
    fi
  done
}
