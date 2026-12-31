# TWRP 12.1 Device Tree — Samsung Galaxy M13 5G (`SM-M136B` / `a13x` / `MT6833`)

Source-built TWRP 12.1 device tree and hardened GitHub Actions CI pipeline for **Samsung Galaxy M13 5G (`SM-M136B`, MediaTek Dimensity 700 / `MT6833`)**, derived 100% from stock firmware **`M136BXXSFDZE4`** (Bootloader Binary **`F`**, Android 12 GRF `SP1A.210812.016`, patch `2026-05-05`).

See [FORENSIC_REPORT.md](FORENSIC_REPORT.md) for the complete binary diff explaining why the old ported `twrp-m136b-ported.tar` (`SM-A146P` / `a14xm` Frankenstein port) failed TAR/MD5 validation, triggered `SECURE CHECK FAIL`, and froze on the unlocked-bootloader warning screen.

## Strict Isolation & Honest Verification Status
- Zero files or constants taken from Exynos `SM-M135F` (`m13`).
- Zero deprecated flags (no `TW_SCREEN_BLANK_ON_BOOT`).
- **Automated CI verification** checks compile integrity, `ANDROID!` magic, exact 40 MiB ceiling, boot header v2 fields, kernel/DTB/recovery_dtbo SHA256, AVB0 footer, ramdisk config cleanliness, `DT_NEEDED` audit, POSIX USTAR header, and `.tar.md5` checksum.
- **Hardware verification** on a physical `SM-M136B` is still required before calling any build tested or stable.
- **FBEv2 Decryption:** Not claimed working on initial bring-up (`aes-256-xts:aes-256-cts:v2+inlinecrypt_optimized` with metadata encryption). Use **Format Data (`yes`)** + **Samsung Multidisabler** if you need writable `/data` in TWRP.

## Safe Flashing Procedure (Odin 3.14.1 / 3.14.4 & Brokkr)
1. Confirm Download Mode shows:
   - `OEM LOCK: OFF (U)`
   - `FRP LOCK: OFF`
   - Clean `KG STATUS` (not `Prenormal` / `Locked`)
   - Bootloader binary **`F`** matching `M136BXXSFDZE4`
2. Keep full matching stock `BL`, `AP`, `CP`, and `HOME_CSC` firmware ready for instant rollback.
3. Uncheck **Auto-Reboot** in Odin.
4. Load:
   - **`AP`**: `twrp-m136b-<run>.tar` or `twrp-m136b-<run>.tar.md5`
   - **`USERDATA`** *(first flash only, to bypass AVB verification without a random blank `vbmeta`)*: stock-derived Magisk-patched `vbmeta.tar` (or generate one from your exact stock `M136BXXSFDZE4` `vbmeta.img` via `scripts/make_vbmeta_disabled.sh`).
5. Immediately after `PASS!`, exit Download Mode and force straight into Recovery so One UI never overwrites TWRP:
   - Hold **Volume Down + Power** (7–10s) until screen goes black → immediately switch to **Volume Up + Power** (with USB connected to PC) until recovery boots.

## Escape Method if a Build Freezes on *"PRESS POWER KEY TO CONTINUE"*
1. While frozen, run `adb devices` first — if detected, immediately pull `adb pull /tmp/recovery.log` and `adb shell dmesg > dmesg.txt` before rebooting.
2. Hold **Volume Down + Power** (7–10s) until the screen goes black → release Power and hold **Volume Up + Volume Down** with PC USB connected to re-enter Download Mode cleanly.

## GitHub Actions Build
Trigger manually via **Actions → Build TWRP for SM-M136B → Run workflow**.
Outputs published as both **Workflow Artifacts** and a **GitHub Release**:
- `twrp-m136b-<run>.tar` (strict POSIX USTAR, root `recovery.img`)
- `twrp-m136b-<run>.tar.md5` (embedded MD5 footer verified in CI)
- `recovery.img`
- `SHA256SUMS.txt`
- `verification-report.txt`
