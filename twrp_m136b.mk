#
# SPDX-License-Identifier: Apache-2.0
#

# Pure 64-bit recovery environment on 64-bit MT6833 kernel (CONFIG_ARM64=y).
# Does NOT modify stock One UI's 32-bit arm32_binder64 system/vendor partitions.
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)
$(call inherit-product, vendor/twrp/config/common.mk)

# Inherit device-specific config
$(call inherit-product, device/samsung/m136b/device.mk)

# Device identifiers (exact match to stock M136BXXSFDZE4 prop.default)
PRODUCT_DEVICE := m136b
PRODUCT_NAME := twrp_m136b
PRODUCT_BRAND := samsung
PRODUCT_MODEL := SM-M136B
PRODUCT_MANUFACTURER := samsung

PRODUCT_GMS_CLIENTID_BASE := android-samsung-ss

PRODUCT_BUILD_PROP_OVERRIDES += \
    TARGET_DEVICE=a13x \
    PRODUCT_NAME=a13xins \
    PRIVATE_BUILD_DESC="a13xins-user 12 SP1A.210812.016 M136BXXSFDZE4 release-keys"

BUILD_FINGERPRINT := samsung/a13xins/a13x:12/SP1A.210812.016/M136BXXSFDZE4:user/release-keys

TARGET_SYSTEM_PROP += device/samsung/m136b/system.prop
