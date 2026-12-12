#!/usr/bin/env bats
# vendor-shim.bats — w-vendor-shim verify must REFUSE what is not Fedora's shim.
#
# The pristine tree passing proves little on its own (sbverify "passes" shim against
# any certificate at all); these cases prove the checks bite. Each tamper is made
# consistent — SHA256SUMS and the PKGBUILD's sums follow the edited file — so only
# the Authenticode check or the anchor pin is left to catch it.

load helpers

setup() {
  python3 -c 'import pefile, cryptography' 2>/dev/null \
    || skip "python-pefile / python-cryptography not installed"
  T="$BATS_TEST_TMPDIR/repo"; V="$T/packages/vendor/shim-signed"
  mkdir -p "$T/scripts" "$T/packages/vendor"
  cp -R "$REPO/packages/vendor/shim-signed" "$V"
  cp "$REPO/scripts/pe-authenticode.py" "$T/scripts/"
}

verify() { cd "$T" && python3 -I "$REPO/devtools/usr/local/bin/w-vendor-shim" verify; }

# Re-pin one file's sum everywhere, the way a careful forger would.
repin() {
  local f="$1" old new
  old="$(awk -v f="$f" '$2==f {print $1}' "$V/SHA256SUMS")"
  new="$(sha256sum "$V/$f" | cut -d' ' -f1)"
  sed -i "s/$old/$new/" "$V/SHA256SUMS" "$V/PKGBUILD"
}

@test "the vendored shim verifies" {
  run verify
  [ "$status" -eq 0 ]
  [[ "$output" == OK* ]]
}

@test "one flipped byte in shim → both Microsoft signatures are refused" {
  python3 -c 'import sys; p=sys.argv[1]; b=bytearray(open(p,"rb").read()); b[0x2000]^=1; open(p,"wb").write(b)' \
    "$V/shimx64.efi"
  repin shimx64.efi
  run verify
  [ "$status" -eq 1 ]
  [[ "$output" == *"shimx64.efi: no valid signature chaining to ms-uefi-ca-2011.pem"* ]]
  [[ "$output" == *"shimx64.efi: no valid signature chaining to ms-uefi-ca-2023.pem"* ]]
}

@test "a shim signed by one Microsoft CA only (Fedora's deleted 16.1-8 shape) is refused" {
  # Drop the second WIN_CERTIFICATE (the 2023 one): the Security directory is outside
  # the Authenticode hash, so the remaining 2011 signature stays valid on its own.
  python3 - "$V/shimx64.efi" <<'EOF'
import struct, sys
p = sys.argv[1]; b = bytearray(open(p, "rb").read())
pe = struct.unpack_from("<I", b, 0x3c)[0]; d = pe + 24 + 112 + 4 * 8
off, _ = struct.unpack_from("<II", b, d)
first = (struct.unpack_from("<I", b, off)[0] + 7) & ~7
struct.pack_into("<I", b, d + 4, first); open(p, "wb").write(b[:off + first])
EOF
  repin shimx64.efi
  run verify
  [ "$status" -eq 1 ]
  [[ "$output" == *"shimx64.efi: no valid signature chaining to ms-uefi-ca-2023.pem"* ]]
  [[ "$output" != *"ms-uefi-ca-2011.pem"* ]]
}

@test "a Microsoft-signed binary in MokManager's place → no Fedora CA chain" {
  cp "$V/shimx64.efi" "$V/mmx64.efi"
  repin mmx64.efi
  run verify
  [ "$status" -eq 1 ]
  [[ "$output" == *"mmx64.efi: no valid signature chaining to fedora-secureboot-ca-2020.pem"* ]]
}

@test "a swapped anchor certificate is refused by its pin" {
  cp "$V/anchors/ms-uefi-ca-2011.pem" "$V/anchors/ms-uefi-ca-2023.pem"
  run verify
  [ "$status" -ne 0 ]
  [[ "$output" == *"anchor ms-uefi-ca-2023.pem does not match its pinned SHA-256"* ]]
}

@test "a file that drifted from SHA256SUMS is reported" {
  printf x >> "$V/mmx64.efi"
  run verify
  [ "$status" -eq 1 ]
  [[ "$output" == *"mmx64.efi: sha256 differs from SHA256SUMS"* ]]
}
