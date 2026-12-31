#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := device/samsung/m136b

# Dynamic partitions (SM-M136B super = 6,777,995,264 B from A13X_EUR_OPEN.pit)
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# Shipping API level (from stock prop.default: ro.product.first_api_level=30)
PRODUCT_SHIPPING_API_LEVEL := 30

# Recovery ramdisk configs (ConfigFS USB, MT6833/Samsung init, clean fstab/twrp.flags)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/recovery.fstab:$(TARGET_COPY_OUT_RECOVERY)/root/system/etc/recovery.fstab \
    $(LOCAL_PATH)/recovery/root/system/etc/twrp.flags:$(TARGET_COPY_OUT_RECOVERY)/root/system/etc/twrp.flags \
    $(LOCAL_PATH)/recovery/root/init.recovery.mt6833.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.mt6833.rc \
    $(LOCAL_PATH)/recovery/root/init.recovery.samsung.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.samsung.rc \
    $(LOCAL_PATH)/recovery/root/init.recovery.usb.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.usb.rc

# Note: SM-M136B is A-only (non-A/B), so no boot@1.x HAL wrapper is required.
# Include minimal fastbootd + dynamic partition tools (lptools already pulled via
# TW_INCLUDE_LPTOOLS := true in BoardConfig.mk).
PRODUCT_PACKAGES += \
    fastbootd \
    android.hardware.fastboot@1.0-impl-mock \
    android.hardware.health@2.1-impl-default \
    android.hardware.health@2.1-service

# Soong namespaces
PRODUCT_SOONG_NAMESPACES += \
    $(LOCAL_PATH)
