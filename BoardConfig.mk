#
# SPDX-License-Identifier: Apache-2.0
#
# TWRP 12.1 BoardConfig for Samsung Galaxy M13 5G (SM-M136B / a13x / MT6833)
# 100% of hardware constants derived from stock firmware M136BXXSFDZE4
# (Binary F, Android 12 GRF base SP1A.210812.016, security patch 2026-05-05,
#  A13X_EUR_OPEN.pit, and embedded kernel IKCONFIG).
# Zero files or constants taken from Exynos SM-M135F (m13).
#

DEVICE_PATH := device/samsung/m136b

# Minimal TWRP manifest build
ALLOW_MISSING_DEPENDENCIES := true

# ==============================================================================
# Architecture
# Stock kernel is 64-bit ARM64 (CONFIG_ARM64=y, CONFIG_COMPAT=y, 4.14.186).
# Stock One UI userspace is 32-bit (armeabi-v7a / arm32_binder64); TWRP runs its
# own self-contained arm64 recovery userspace and does NOT alter One UI vendor.
# ==============================================================================
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a55
TARGET_SUPPORTS_64_BIT_APPS := true
TARGET_USES_64_BIT_BINDER := true

# ==============================================================================
# Bootloader & Platform (verified from stock prop.default & dtb)
# ==============================================================================
TARGET_BOOTLOADER_BOARD_NAME := a13x
TARGET_NO_BOOTLOADER := true
TARGET_BOARD_PLATFORM := mt6833
BOARD_HAS_MTK_HARDWARE := true

# ==============================================================================
# Kernel & Boot Image Header v2 (exact match to stock M136BXXSFDZE4 recovery.img)
# Verified offsets:
#   kernel_addr  = 0x40078000 + 0x00008000 = 0x40080000
#   ramdisk_addr = 0x40078000 + 0x11088000 = 0x51100000
#   tags_addr    = 0x40078000 + 0x07c08000 = 0x47C80000
#   dtb_addr     = 0x40078000 + 0x07c08000 = 0x47C80000
#   second_size  = 0 (stock second_addr = 0x00000000)
#   pagesize     = 2048, header_version = 2, name = SRPUH17A015
#   os_version   = 12.0.0, os_patch_level = 2026-05 (raw = 0x180001A5)
# ==============================================================================
BOARD_BOOTIMG_HEADER_VERSION := 2
BOARD_KERNEL_BASE := 0x40078000
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x11088000
BOARD_KERNEL_TAGS_OFFSET := 0x07c08000
BOARD_DTB_OFFSET := 0x07c08000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_CMDLINE := bootopt=64S3,32N2,64N2 loop.max_part=7

# Prebuilt exact stock Image.gz (15,637,327 B), dtb (142,697 B, DTBO-table format),
# and recovery_dtbo (106,638 B) extracted directly from M136BXXSFDZE4 recovery.img.
TARGET_FORCE_PREBUILT_KERNEL := true
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/kernel
TARGET_PREBUILT_DTB := $(DEVICE_PATH)/prebuilt/dtb.img
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/dtbo.img
BOARD_INCLUDE_RECOVERY_DTBO := true
BOARD_INCLUDE_DTB_IN_BOOTIMG :=

BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOTIMG_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --kernel_offset $(BOARD_KERNEL_OFFSET)
BOARD_MKBOOTIMG_ARGS += --ramdisk_offset $(BOARD_RAMDISK_OFFSET)
BOARD_MKBOOTIMG_ARGS += --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb_offset $(BOARD_DTB_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb $(TARGET_PREBUILT_DTB)
BOARD_MKBOOTIMG_ARGS += --board SRPUH17A015

# ==============================================================================
# Partitions & Dynamic Partitions (exact bytes from A13X_EUR_OPEN.pit)
# NOTE: Stock kernel has `# CONFIG_EROFS_FS is not set`. All dynamic partitions
# in stock recovery.fstab and fstab.mt6833 are ext4; /data is f2fs.
# ==============================================================================
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 33554432
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 41943040
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_CACHEIMAGE_PARTITION_SIZE := 209715200
BOARD_HAS_LARGE_FILESYSTEM := true

BOARD_SYSTEMIMAGE_PARTITION_TYPE := ext4
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_ODMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_ODM := odm

# super = 6,777,995,264 B (13,238,272 sectors * 512) from A13X_EUR_OPEN.pit
# Reserve 4 MiB (4,194,304 B) for LP metadata header.
BOARD_SUPER_PARTITION_SIZE := 6777995264
BOARD_SUPER_PARTITION_GROUPS := samsung_dynamic_partitions
BOARD_SAMSUNG_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_ext vendor product odm
BOARD_SAMSUNG_DYNAMIC_PARTITIONS_SIZE := 6773800960

TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_USES_MKE2FS := true

# ==============================================================================
# Verified Boot (AVB 2.0) - matches stock recovery.img alg=2 (SHA256_RSA4096),
# rollback_index=0. Stock vbmeta.img MUST be patched (Magisk / disabled flags)
# on first flash because stock vbmeta verifies recovery, prism, optics, etc.
# ==============================================================================
BOARD_AVB_ENABLE := true
BOARD_AVB_RECOVERY_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_RECOVERY_ALGORITHM := SHA256_RSA4096
BOARD_AVB_RECOVERY_ROLLBACK_INDEX := 0
BOARD_AVB_RECOVERY_ROLLBACK_INDEX_LOCATION := 1

# Match stock M136BXXSFDZE4 security patch & OS version (do NOT spoof 2099-12-31
# during initial bring-up without FBE decryption).
PLATFORM_VERSION := 12
PLATFORM_SECURITY_PATCH := 2026-05-05
VENDOR_SECURITY_PATCH := 2026-05-05

# ==============================================================================
# Display, Backlight & Graphics
# Verified from stock IKCONFIG (CONFIG_LCM_WIDTH=720, CONFIG_LCM_HEIGHT=1600,
# CONFIG_DRM_MEDIATEK=y, CONFIG_SMCDSD_PANEL_A13X=y), stock prop.default
# (ro.sf.lcd_density=300), and stock dtb (lcd-backlight, max-brightness=255).
# NO deprecated TW_SCREEN_BLANK_ON_BOOT flag is used.
# ==============================================================================
DEVICE_RESOLUTION := 720x1600
TARGET_SCREEN_WIDTH := 720
TARGET_SCREEN_HEIGHT := 1600
TARGET_SCREEN_DENSITY := 300
TARGET_RECOVERY_PIXEL_FORMAT := "RGBX_8888"

TW_THEME := portrait_hdpi
TW_GRAPHICS_FORCE_USE_LINELENGTH := true
TW_BRIGHTNESS_PATH := "/sys/class/leds/lcd-backlight/brightness"
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 150
TW_NO_SCREEN_BLANK := true

# ==============================================================================
# Samsung MT6833 Recovery Features & Bring-up Flags
# ==============================================================================
TW_HAS_DOWNLOAD_MODE := true
TW_NO_REBOOT_BOOTLOADER := true
TW_USE_MODEL_HARDWARE_ID_FOR_DEVICE_ID := true
TW_INCLUDE_LPTOOLS := true
TW_INCLUDE_REPACKTOOLS := true
TW_INCLUDE_RESETPROP := true
TW_EXCLUDE_DEFAULT_USB_INIT := true
TW_EXCLUDE_TWRPAPP := true
TW_NO_EXFAT_FUSE := true
TW_EXTRA_LANGUAGES := false
TW_USE_TOOLBOX := true

# Logging & early bring-up diagnostics (CI toggles TWRP_EVENT_LOGGING if requested)
TWRP_INCLUDE_LOGCAT := true
TARGET_USES_LOGD := true
TWRP_EVENT_LOGGING := true
