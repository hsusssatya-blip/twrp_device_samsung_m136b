# Step 2 Forensic Binary Diff Report — SM-M136B (`M136BXXSFDZE4` vs. `twrp-m136b-ported.tar`)

All findings below were extracted directly from `D:\Pcsem\M136b\m136b dze4\` (`AP_M136BXXSFDZE4...`, `BL_M136BXXSFDZE4...`, `CSC_ODM_M136BODMFDZE4...`), `D:\Pcsem\M136b\twrp-m136b-ported.tar`, and `D:\Pcsem\M136b\M136-Patched-Recovery.zip`.

## Summary of Audited Binaries

| Image | Size (bytes) | Origin / Build | Boot Header | AVB / Samsung Marker |
| :--- | ---: | :--- | :--- | :--- |
| Stock `recovery.img` | `41,943,040` | `M136BXXSFDZE4` (BL `F`, `a13xins`, 2026-06-05) | v2, `12.0.0` / `2026-05`, `SRPUH17A015` | `SEANDROIDENFORCE` + `SignerVer02` + `AVB0` (`alg=2`, `rb=0`) + `AVBf` |
| Stock `boot.img` | `33,554,432` | `M136BXXSFDZE4` (BL `F`, `a13xins`, 2026-06-05) | v2, `12.0.0` / `2026-05`, `SRPUH17A015` | `SEANDROIDENFORCE` + `SignerVer02` + `AVB0` (`alg=2`, `rb=0`) + `AVBf` |
| Ported `twrp-m136b-ported.tar` → `recovery.img` | `35,231,744` | **physwizz `twrp_a14xm-eng`** (`SM-A146P`, TWRP `3.7.0_11-1`, 2023-04-25) | v2, `11.0.0` / `2099-12`, board `""`, extra `buildvariant=eng` | **NONE** (no `AVBf`, no `AVB0`, no `SEANDROIDENFORCE`) |
| `M136-Patched-Recovery.zip` → `fastbootd-recovery.tar.md5` | `41,943,040` | **Old 2023-02 stock** (`SRPUH17A002`) | v2, `12.0.0` / `2023-02`, `SRPUH17A002` | `SEANDROIDENFORCE` + `AVB0` (`alg=2`, `rb=0`) — **do NOT flash on Binary `F`!** |

## Discrepancy & Root-Cause Matrix

| Field | Stock `M136BXXSFDZE4` | Buggy `twrp-m136b-ported.tar` | Impact / Tagged Symptom |
| :--- | :--- | :--- | :--- |
| **TAR container header (offset 257)** | Expected POSIX USTAR (`b"ustar\x00"`, ver `b"00"`) | GNU oldgnu (`b"ustar "`, ver `b" \x00"`, uid `10291` / gid `1023`) | **Odin & Brokkr 2.5.0 rejection (`Not a valid tar archive`)** |
| **Kernel binary (`Image.gz`)** | `15,637,327` B (`dpi@SWDK6710`, sha256 `c292422d...` raw) | `15,639,849` B (`dpi@21DN4307`, sha256 `c190cc24...` raw) | **Warning-screen freeze / early boot mismatch** |
| **`os_version` / `os_patch_level`** | `12.0.0` / `2026-05` (`0x180001A5`) | `11.0.0` / `2099-12` (`0x1600063C`) | **`SECURE CHECK FAIL` / anti-rollback / bootloader mismatch** |
| **`board` / `name` header field** | `SRPUH17A015` | `""` (empty) | Header mismatch vs stock BL `F` |
| **`cmdline`** | `bootopt=64S3,32N2,64N2 loop.max_part=7` | `bootopt=64S3,32N2,64N2 loop.max_part=7 buildvariant=eng` | Unexpected kernel cmdline flag |
| **AVB 2.0 footer & Samsung marker** | `SEANDROIDENFORCE` + `SignerVer02` + `AVB0` (`SHA256_RSA4096`, `rollback_index=0`) + `AVBf` | Missing entirely (`AVBf_footer_magic='    '`) | **`SECURE CHECK FAIL : recovery`** |
| **Stock `vbmeta.img` chain** | Verifies `recovery`, `boot`, `prism`, `optics`, `vbmeta_system`, etc. (`flags=0`) | Port had no matching stock-derived disabled `vbmeta.img` | **`SECURE CHECK FAIL : recovery` / `: vbmeta`** |
| **`recovery_dtbo` & `dtb`** | `106,638` B (`88b70606...`) & `142,697` B (`15bab808...`) | Identical hashes (copied from stock) | OK |
| **Display resolution / DPI** | `720x1600` (`CONFIG_LCM_WIDTH="720"`, `CONFIG_LCM_HEIGHT="1600"`, `300` dpi) | `1080x1920` (`twres/splash.xml`, `450` dpi — from `SM-A146P`) | **Display takeover / black or broken GUI** |
| **Backlight path & max** | `/sys/class/leds/lcd-backlight/brightness`, `max-brightness=255` (`led-bits=8`) | Not aligned to `a13x` | Backlight off / black screen risk |
| **USB init script** | ConfigFS (`sys.usb.configfs=1`, `/sys/class/udc/musb-hdrc/device/cmode 2`) | Legacy `/sys/class/android_usb/android0/*` | **Dead ADB/MTP even if recovery booted** |
| **`init.recovery.samsung.rc`** | Clean `rm /efs`, `mkdir /efs`, `mkdir /sec_efs`, `siop_level 0` | Typo `{ro.boot.bootdevice}` (missing `$`), stray top-level `export`, fake `avb_version 1.2` | **Silent init breakage / no bootdevice symlink** |
| **`recovery.fstab` / `twrp.flags`** | `ext4` for dynamic partitions (`# CONFIG_EROFS_FS is not set`), `f2fs` for `/data` | Literal UTF-8 NBSP (`0xC2 0xA0`), `erofs` entries, duplicate `/mnt/vendor/efs`, non-existent `a14xm` partitions (`lk2`, `logo`, `tee2`, `otp`, etc.) | **Mount/parse failures** |
| **Userspace / arch consistency** | Stock kernel `CONFIG_ARM64=y` (`CONFIG_COMPAT=y`); stock One UI userspace `armeabi-v7a` (`zygote32`) | Ported `arm64` binary mixed with `ro.zygote=zygote32` (`a14xm` Frankenstein) | Inconsistent props/env |

## Key Stock Hardware Facts Extracted (`M136BXXSFDZE4`)
- **Codename:** `a13x` (`a13xins`), `SM-M136B`, `MT6833`, `SM-M136B_SWA_INS_MKEY1`
- **Kernel:** `4.14.186-28583815` (`dpi@SWDK6710`, `Image.gz`, `CONFIG_ARM64=y`, `CONFIG_COMPAT=y`, `CONFIG_EROFS_FS` **not set**)
- **PIT (`A13X_EUR_OPEN.pit`, 55 entries):**
  - `boot`: `33,554,432` B (32 MiB)
  - `recovery`: `41,943,040` B (40 MiB)
  - `dtbo`: `8,388,608` B (8 MiB)
  - `cache`: `209,715,200` B (200 MiB)
  - `super`: `6,777,995,264` B (6,464 MiB)
- **Touch drivers (all built-in `=y`, zero `.ko` in stock recovery):** `nt36523`/`nt36525c`, `ovt_td4150`/`td4160`, `himax_hx83108a` (note: `recovery_dtbo` lists `/vendor/firmware/tsp_*` paths; if touch fails on hardware test #1, inspect `dmesg` for firmware request failures).
- **Display/Backlight:** `CONFIG_SMCDSD_PANEL_A13X=y`, `CONFIG_DRM_MEDIATEK=y`, `720x1600`, `300` dpi, `/sys/class/leds/lcd-backlight/brightness`, `max-brightness=255`.
- **Storage / Crypto:** Dynamic partitions (`system`, `system_ext`, `vendor`, `product`, `odm` — `ext4`), `/data` (`f2fs`, `fscompress`, `length=-16384`, `fileencryption=aes-256-xts:aes-256-cts:v2+inlinecrypt_optimized`, `keydirectory=/metadata/vold/metadata_encryption`).
