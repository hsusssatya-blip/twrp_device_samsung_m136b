#!/usr/bin/env bash
set -euo pipefail

# Generates a stock-derived disabled-verification vbmeta.img (AVB flags = 0x3)
# from your EXACT matching stock M136BXXSFDZE4 vbmeta.img (NEVER a generic blank vbmeta).
# Usage:
#   ./make_vbmeta_disabled.sh /path/to/stock/vbmeta.img /path/to/out_dir
#
# Note: Prefer Magisk's patched AP/vbmeta when rooting with Magisk; this helper
# strictly preserves Samsung's exact stock AVB0 header & SignerVer02 trailer and
# only sets AVB_VBMETA_IMAGE_FLAGS_HASHTREE_DISABLED | VERIFICATION_DISABLED (0x3).

STOCK_VB="${1:?Path to stock vbmeta.img required}"
OUT_DIR="${2:?Output directory required}"
mkdir -p "${OUT_DIR}"

OUT_IMG="${OUT_DIR}/vbmeta.img"
cp -f "${STOCK_VB}" "${OUT_IMG}"

python3 - "${OUT_IMG}" <<'PYEOF'
import struct, sys
p = sys.argv[1]
b = bytearray(open(p, "rb").read())
if b[:4] != b"AVB0":
    sys.exit("FAIL: input is not a valid AVB0 vbmeta.img")
old_flags = struct.unpack_from(">I", b, 120)[0]
new_flags = 0x00000003  # HASHTREE_DISABLED | VERIFICATION_DISABLED
struct.pack_into(">I", b, 120, new_flags)
open(p, "wb").write(b)
print(f"Updated stock vbmeta.img flags: 0x{old_flags:08X} -> 0x{new_flags:08X} (size={len(b)} bytes)")
PYEOF

TAR_NAME="vbmeta-m136b-stock-disabled.tar"
STAGE="$(mktemp -d)"
trap 'rm -rf "${STAGE}"' EXIT
cp -f "${OUT_IMG}" "${STAGE}/vbmeta.img"
(cd "${STAGE}" && tar --format=ustar --owner=0 --group=0 --numeric-owner -cf "${OUT_DIR}/${TAR_NAME}" vbmeta.img)
cp -f "${OUT_DIR}/${TAR_NAME}" "${STAGE}/${TAR_NAME}"
(cd "${STAGE}" && md5sum -t "${TAR_NAME}" >> "${TAR_NAME}")
mv -f "${STAGE}/${TAR_NAME}" "${OUT_DIR}/${TAR_NAME}.md5"
echo "Created ${OUT_DIR}/${TAR_NAME} and ${OUT_DIR}/${TAR_NAME}.md5"
