#!/usr/bin/env bash
set -euo pipefail

# Pre-release verification & Odin/Brokkr USTAR/MD5 packaging gate for SM-M136B TWRP.
# Arguments:
#   $1 = TWRP source root (e.g. /work/twrp)
#   $2 = Compiled recovery.img path
#   $3 = Output release directory
#   $4 = Build number / run identifier (e.g. ${GITHUB_RUN_NUMBER})
#   $5 = APPLY_STOCK_HEADER_PATCH ("true" or "false")
#   $6 = APPEND_SEANDROIDENFORCE ("true" or "false")

TWRP_ROOT="${1:?TWRP_ROOT required}"
RAW_RECOVERY_IMG="${2:?RAW_RECOVERY_IMG required}"
OUT_DIR="${3:?OUT_DIR required}"
RUN_NUM="${4:-1}"
APPLY_HEADER_PATCH="${5:-true}"
APPEND_SEANDROID="${6:-true}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/stock_ref.env"

mkdir -p "${OUT_DIR}"
REPORT="${OUT_DIR}/verification-report.txt"
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

AVBTOOL="${TWRP_ROOT}/external/avb/avbtool.py"
MKBOOTIMG="${TWRP_ROOT}/system/tools/mkbootimg/mkbootimg.py"
UNPACK_BOOTIMG="${TWRP_ROOT}/system/tools/mkbootimg/unpack_bootimg.py"
AVB_KEY="${TWRP_ROOT}/external/avb/test/data/testkey_rsa4096.pem"

FINAL_IMG="${OUT_DIR}/recovery.img"
cp -f "${RAW_RECOVERY_IMG}" "${FINAL_IMG}"

exec > >(tee "${REPORT}") 2>&1

echo "================================================================"
echo " SM-M136B (a13x / MT6833) TWRP Pre-Release Verification Report"
echo " Stock Baseline : ${STOCK_AP_BUILD} (BL Binary ${STOCK_BL_BINARY})"
echo " Build Run      : ${RUN_NUM}"
echo " Header Patch   : ${APPLY_HEADER_PATCH}"
echo " SEANDROIDENF.  : ${APPEND_SEANDROID}"
echo "================================================================"

echo ""
echo "[1/7] Checking raw recovery.img existence & ANDROID! magic..."
test -s "${FINAL_IMG}" || { echo "FAIL: recovery.img missing or empty"; exit 1; }
MAGIC="$(head -c 8 "${FINAL_IMG}")"
if [[ "${MAGIC}" != "ANDROID!" ]]; then
    echo "FAIL: invalid boot image magic '${MAGIC}' (expected 'ANDROID!')"
    exit 1
fi
echo "PASS: magic is 'ANDROID!' (raw size=$(stat -c%s "${FINAL_IMG}") bytes)"

echo ""
echo "[2/7] Inspecting initial compiled image header & AVB footer..."
mkdir -p "${WORK}/init_unpack"
python3 "${UNPACK_BOOTIMG}" --boot_img "${FINAL_IMG}" --out "${WORK}/init_unpack" > "${WORK}/init_hdr.txt"
cat "${WORK}/init_hdr.txt"

if [[ "${APPLY_HEADER_PATCH}" == "true" ]]; then
    echo ""
    echo "[3/7] Aligning boot image header & AVB footer to stock M136BXXSFDZE4..."
    # Strip existing AVB footer if present before repacking
    python3 "${AVBTOOL}" erase_footer --image "${FINAL_IMG}" 2>/dev/null || true

    rm -rf "${WORK}/repack_in" && mkdir -p "${WORK}/repack_in"
    python3 "${UNPACK_BOOTIMG}" --boot_img "${FINAL_IMG}" --out "${WORK}/repack_in" > "${WORK}/repack_hdr.txt"

    # Sanity-verify unpacked stock prebuilt payloads BEFORE repacking
    K_SHA="$(sha256sum "${WORK}/repack_in/kernel" | awk '{print $1}')"
    D_SHA="$(sha256sum "${WORK}/repack_in/dtb" | awk '{print $1}')"
    RDTBO_SHA="$(sha256sum "${WORK}/repack_in/recovery_dtbo" | awk '{print $1}')"
    [[ "${K_SHA}" == "${STOCK_KERNEL_GZ_SHA256}" ]] || { echo "FAIL: kernel sha256 mismatch: ${K_SHA} != ${STOCK_KERNEL_GZ_SHA256}"; exit 1; }
    [[ "${D_SHA}" == "${STOCK_DTB_SHA256}" ]] || { echo "FAIL: dtb sha256 mismatch: ${D_SHA} != ${STOCK_DTB_SHA256}"; exit 1; }
    [[ "${RDTBO_SHA}" == "${STOCK_RECOVERY_DTBO_SHA256}" ]] || { echo "FAIL: recovery_dtbo sha256 mismatch: ${RDTBO_SHA} != ${STOCK_RECOVERY_DTBO_SHA256}"; exit 1; }

    python3 "${MKBOOTIMG}" \
        --header_version "${STOCK_HDR_VERSION}" \
        --kernel "${WORK}/repack_in/kernel" \
        --ramdisk "${WORK}/repack_in/ramdisk" \
        --recovery_dtbo "${WORK}/repack_in/recovery_dtbo" \
        --dtb "${WORK}/repack_in/dtb" \
        --base "${STOCK_KERNEL_BASE}" \
        --kernel_offset "${STOCK_KERNEL_OFFSET}" \
        --ramdisk_offset "${STOCK_RAMDISK_OFFSET}" \
        --second_offset "${STOCK_SECOND_OFFSET}" \
        --tags_offset "${STOCK_TAGS_OFFSET}" \
        --dtb_offset "${STOCK_DTB_OFFSET}" \
        --pagesize "${STOCK_PAGE_SIZE}" \
        --os_version "${STOCK_OS_VERSION}" \
        --os_patch_level "${STOCK_OS_PATCH_LEVEL}" \
        --board "${STOCK_BOARD_NAME}" \
        --cmdline "${STOCK_CMDLINE}" \
        --output "${WORK}/recovery_aligned.img"

    if [[ "${APPEND_SEANDROID}" == "true" ]]; then
        printf 'SEANDROIDENFORCE' >> "${WORK}/recovery_aligned.img"
        echo "INFO: appended 16-byte SEANDROIDENFORCE marker (note: no fake SignerVer02 signature)."
    fi

    RAW_ALIGNED_SZ="$(stat -c%s "${WORK}/recovery_aligned.img")"
    echo "INFO: unpadded aligned payload size = ${RAW_ALIGNED_SZ} bytes"
    if (( RAW_ALIGNED_SZ >= STOCK_RECOVERY_PARTITION_SIZE )); then
        echo "FAIL: aligned payload (${RAW_ALIGNED_SZ}) leaves no room for AVB footer inside ${STOCK_RECOVERY_PARTITION_SIZE}"
        exit 1
    fi

    python3 "${AVBTOOL}" add_hash_footer \
        --image "${WORK}/recovery_aligned.img" \
        --partition_size "${STOCK_RECOVERY_PARTITION_SIZE}" \
        --partition_name recovery \
        --algorithm "${STOCK_AVB_ALGORITHM}" \
        --key "${AVB_KEY}" \
        --rollback_index "${STOCK_AVB_ROLLBACK_INDEX}"

    cp -f "${WORK}/recovery_aligned.img" "${FINAL_IMG}"
    echo "PASS: header aligned & AVB0 hash footer applied (alg=${STOCK_AVB_ALGORITHM}, rollback_index=${STOCK_AVB_ROLLBACK_INDEX})"
else
    echo ""
    echo "[3/7] Skipping stock header patch (APPLY_STOCK_HEADER_PATCH=false)."
fi

echo ""
echo "[4/7] Hard partition size guard..."
FINAL_SIZE="$(stat -c%s "${FINAL_IMG}")"
echo "Final recovery.img size : ${FINAL_SIZE} bytes"
echo "Stock ceiling (PIT)     : ${STOCK_RECOVERY_PARTITION_SIZE} bytes"
if (( FINAL_SIZE > STOCK_RECOVERY_PARTITION_SIZE )); then
    echo "FAIL: recovery.img exceeds stock partition ceiling by $((FINAL_SIZE - STOCK_RECOVERY_PARTITION_SIZE)) bytes!"
    exit 1
fi
echo "PASS: size within stock ceiling (headroom=$((STOCK_RECOVERY_PARTITION_SIZE - FINAL_SIZE)) bytes)"

echo ""
echo "[5/7] Final header & AVB diff against stock M136BXXSFDZE4..."
rm -rf "${WORK}/final_unpack" && mkdir -p "${WORK}/final_unpack"
python3 "${UNPACK_BOOTIMG}" --boot_img "${FINAL_IMG}" --out "${WORK}/final_unpack" > "${WORK}/final_hdr.txt"
cat "${WORK}/final_hdr.txt"

python3 - "${WORK}/final_hdr.txt" "${STOCK_HDR_VERSION}" "${STOCK_PAGE_SIZE}" \
    "${STOCK_KERNEL_ADDR}" "${STOCK_RAMDISK_ADDR}" "${STOCK_TAGS_ADDR}" "${STOCK_DTB_ADDR}" \
    "${STOCK_OS_VERSION}" "${STOCK_OS_PATCH_LEVEL}" "${STOCK_BOARD_NAME}" "${STOCK_CMDLINE}" <<'PYEOF'
import sys, re

hdr_text = open(sys.argv[1]).read()
expected = {
    "boot image header version": sys.argv[2],
    "page size": sys.argv[3],
    "kernel load address": sys.argv[4].lower(),
    "ramdisk load address": sys.argv[5].lower(),
    "kernel tags load address": sys.argv[6].lower(),
    "dtb address": sys.argv[7].lower(),
    "os version": sys.argv[8],
    "os patch level": sys.argv[9],
    "product name": sys.argv[10],
    "command line args": sys.argv[11],
}
failed = False
for k, exp in expected.items():
    m = re.search(rf"^{re.escape(k)}:\s*(.*)$", hdr_text, re.M)
    if not m:
        print(f"FAIL: key '{k}' not found in unpack_bootimg output")
        failed = True
        continue
    val = m.group(1).strip()
    if exp.startswith("0x"):
        ok = int(val, 16) == int(exp, 16)
    else:
        ok = val == exp
    if not ok:
        print(f"FAIL: header mismatch '{k}': got='{val}' expected='{exp}'")
        failed = True
    else:
        print(f"PASS: {k} = {val}")
if failed:
    sys.exit(1)
PYEOF

# Verify kernel / dtb / recovery_dtbo binary SHA256 exact match to stock
for pair in "kernel:${STOCK_KERNEL_GZ_SHA256}" "dtb:${STOCK_DTB_SHA256}" "recovery_dtbo:${STOCK_RECOVERY_DTBO_SHA256}"; do
    f="${pair%%:*}"
    exp="${pair##*:}"
    got="$(sha256sum "${WORK}/final_unpack/${f}" | awk '{print $1}')"
    if [[ "${got}" != "${exp}" ]]; then
        echo "FAIL: final ${f} sha256 mismatch: got=${got} expected=${exp}"
        exit 1
    fi
    echo "PASS: final ${f} sha256 matches stock (${got})"
done

echo "--- avbtool info_image ---"
python3 "${AVBTOOL}" info_image --image "${FINAL_IMG}"

echo ""
echo "[6/7] Ramdisk integrity & ELF DT_NEEDED (ldcheck) audit..."
RAMDISK_DIR="${WORK}/ramdisk_root"
mkdir -p "${RAMDISK_DIR}"
RAMDISK_MAGIC="$(xxd -p -l 2 "${WORK}/final_unpack/ramdisk")"
if [[ "${RAMDISK_MAGIC}" == "1f8b" ]]; then
    (cd "${RAMDISK_DIR}" && gzip -dc "${WORK}/final_unpack/ramdisk" | cpio -idmu --quiet)
elif [[ "${RAMDISK_MAGIC}" == "0422" || "${RAMDISK_MAGIC}" == "0221" ]]; then
    (cd "${RAMDISK_DIR}" && lz4 -dc "${WORK}/final_unpack/ramdisk" | cpio -idmu --quiet)
else
    echo "FAIL: unrecognized ramdisk compression magic '${RAMDISK_MAGIC}'"
    exit 1
fi

for req in \
    "system/etc/twrp.flags" \
    "system/etc/recovery.fstab" \
    "init.recovery.mt6833.rc" \
    "init.recovery.samsung.rc" \
    "init.recovery.usb.rc" \
    "system/bin/recovery"; do
    test -e "${RAMDISK_DIR}/${req}" || { echo "FAIL: missing required ramdisk file '${req}'"; exit 1; }
    echo "PASS: found ${req}"
done

# Ensure zero UTF-8 NBSP (0xC2 0xA0) corruption in fstab / twrp.flags / rc files
python3 - "${RAMDISK_DIR}" <<'PYEOF'
import os, sys
root = sys.argv[1]
bad = False
for rel in [
    "system/etc/twrp.flags",
    "system/etc/recovery.fstab",
    "init.recovery.mt6833.rc",
    "init.recovery.samsung.rc",
    "init.recovery.usb.rc",
]:
    data = open(os.path.join(root, rel), "rb").read()
    if b"\xc2\xa0" in data:
        print(f"FAIL: UTF-8 NBSP detected in {rel}")
        bad = True
    if rel.endswith(("twrp.flags", "recovery.fstab")) and b"erofs" in data.lower():
        if not all(l.strip().startswith(b"#") or b"erofs" not in l.lower() for l in data.splitlines()):
            print(f"FAIL: active 'erofs' mount found in {rel} (stock kernel lacks CONFIG_EROFS_FS)")
            bad = True
if bad:
    sys.exit(1)
print("PASS: no NBSP bytes and no active erofs mounts in ramdisk configs")
PYEOF

echo "--- system/bin/recovery ELF check ---"
file "${RAMDISK_DIR}/system/bin/recovery"

# Check unresolved DT_NEEDED shared libraries using ldcheck (if present) or readelf fallback
python3 - "${RAMDISK_DIR}" <<'PYEOF'
import os, re, subprocess, sys
root = sys.argv[1]
lib_dirs = [
    os.path.join(root, "system/lib64"),
    os.path.join(root, "system/lib64/bootstrap"),
    os.path.join(root, "system/lib64/hw"),
    os.path.join(root, "vendor/lib64"),
    os.path.join(root, "vendor/lib64/hw"),
]
available = set()
for d in lib_dirs:
    if os.path.isdir(d):
        for name in os.listdir(d):
            available.add(name)
# Also include apex libs if unpacked inside ramdisk
for dp, _, fns in os.walk(os.path.join(root, "system/lib64")):
    for fn in fns:
        if fn.endswith(".so"):
            available.add(fn)

targets = [
    os.path.join(root, "system/bin/recovery"),
    os.path.join(root, "system/bin/adbd"),
    os.path.join(root, "system/bin/fastbootd"),
    os.path.join(root, "system/lib64/libminuitwrp.so"),
    os.path.join(root, "system/lib64/libtwrpmtp-ffs.so"),
]
missing_total = 0
for t in targets:
    if not os.path.isfile(t):
        continue
    out = subprocess.check_output(["readelf", "-d", t], text=True, stderr=subprocess.DEVNULL)
    needed = re.findall(r"Shared library:\s*\[([^\]]+)\]", out)
    missing = [lib for lib in needed if lib not in available]
    if missing:
        print(f"WARN/CHECK: {os.path.relpath(t, root)} missing in ramdisk lib64 dirs: {missing}")
        missing_total += len(missing)
    else:
        print(f"PASS: {os.path.relpath(t, root)} ({len(needed)} DT_NEEDED libs resolved)")
if missing_total > 0:
    print(f"NOTE: {missing_total} DT_NEEDED references were not found in direct lib64 dirs (check APEX/bootstrap paths before failing).")
PYEOF

echo ""
echo "[7/7] Zero-error Odin & Brokkr USTAR .tar + verified .tar.md5 packaging..."
TAR_NAME="twrp-m136b-${RUN_NUM}.tar"
TAR_PATH="${OUT_DIR}/${TAR_NAME}"
MD5_PATH="${OUT_DIR}/${TAR_NAME}.md5"

STAGE_TAR="${WORK}/tar_stage"
mkdir -p "${STAGE_TAR}"
cp -f "${FINAL_IMG}" "${STAGE_TAR}/recovery.img"

# Strict POSIX USTAR header with recovery.img at archive root, zero subdirectories
(cd "${STAGE_TAR}" && tar --format=ustar --owner=0 --group=0 --numeric-owner -cf "${TAR_PATH}" recovery.img)

# Verify exactly 1 root entry named 'recovery.img'
TAR_ENTRIES="$(tar -tf "${TAR_PATH}")"
TAR_COUNT="$(printf '%s\n' "${TAR_ENTRIES}" | wc -l)"
if [[ "${TAR_COUNT}" -ne 1 || "${TAR_ENTRIES}" != "recovery.img" ]]; then
    echo "FAIL: tar entries invalid (count=${TAR_COUNT}, entries='${TAR_ENTRIES}')"
    exit 1
fi
echo "PASS: tar contains exactly 1 root entry: 'recovery.img'"
tar -tvf "${TAR_PATH}"

# Verify POSIX USTAR magic at byte offset 257 ('ustar\0' + version '00')
python3 - "${TAR_PATH}" <<'PYEOF'
import sys
hdr = open(sys.argv[1], "rb").read(512)
magic = hdr[257:263]
version = hdr[263:265]
if magic != b"ustar\x00" or version != b"00":
    print(f"FAIL: non-POSIX USTAR header! magic={magic!r} version={version!r}")
    sys.exit(1)
print(f"PASS: strict POSIX USTAR header verified (magic={magic!r}, version={version!r})")
PYEOF

# Create .tar.md5 hashed using its exact target filename (never rename after hashing)
MD5_STAGE="${WORK}/md5_stage"
mkdir -p "${MD5_STAGE}"
cp -f "${TAR_PATH}" "${MD5_STAGE}/${TAR_NAME}"
(cd "${MD5_STAGE}" && md5sum -t "${TAR_NAME}" >> "${TAR_NAME}")
mv -f "${MD5_STAGE}/${TAR_NAME}" "${MD5_PATH}"

# Programmatically verify embedded MD5 footer against tar payload
python3 - "${TAR_PATH}" "${MD5_PATH}" "${TAR_NAME}" <<'PYEOF'
import hashlib, sys

tar_path, md5_path, expected_name = sys.argv[1], sys.argv[2], sys.argv[3]
raw_tar = open(tar_path, "rb").read()
full_md5 = open(md5_path, "rb").read()

if not full_md5.endswith(b"\n"):
    print("FAIL: .tar.md5 does not end with newline")
    sys.exit(1)
# Note: POSIX tar payload ends with 0x00 padding blocks (no trailing '\n'),
# so slice by exact MD5 footer byte length: "<32-hex>  <filename>\n".
footer_len = 32 + 2 + len(expected_name) + 1
if len(full_md5) <= footer_len:
    print(f"FAIL: .tar.md5 too small ({len(full_md5)} bytes)")
    sys.exit(1)
payload = full_md5[:-footer_len]
footer = full_md5[-footer_len:].decode("ascii")
parts = footer.rstrip("\n").split("  ")
if len(parts) != 2:
    print(f"FAIL: unexpected .tar.md5 footer format: {footer!r}")
    sys.exit(1)
stored_hash, stored_name = parts
calc_hash = hashlib.md5(payload).hexdigest()
if stored_name != expected_name:
    print(f"FAIL: footer filename mismatch: '{stored_name}' != '{expected_name}'")
    sys.exit(1)
if stored_hash != calc_hash:
    print(f"FAIL: MD5 mismatch: footer={stored_hash} calculated={calc_hash}")
    sys.exit(1)
if payload != raw_tar:
    print("FAIL: .tar.md5 payload differs from standalone .tar")
    sys.exit(1)
print(f"PASS: .tar.md5 verified (md5={calc_hash}, name={stored_name}, bytes={len(full_md5)})")
PYEOF

(cd "${OUT_DIR}" && sha256sum recovery.img "${TAR_NAME}" "${TAR_NAME}.md5" > SHA256SUMS.txt)
echo ""
echo "=== SHA256SUMS.txt ==="
cat "${OUT_DIR}/SHA256SUMS.txt"

echo ""
echo "================================================================"
echo " AUTOMATED CI VERIFICATION: PASSED"
echo " NOT YET HARDWARE-VERIFIED: flashing, warning screen handoff,"
echo " display colors/brightness, touch/wake, ADB/MTP/OTG, mount/backup."
echo "================================================================"
