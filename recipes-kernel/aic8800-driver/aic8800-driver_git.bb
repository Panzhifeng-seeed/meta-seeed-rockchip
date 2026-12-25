SUMMARY = "AIC8800 SDIO WiFi/BT out-of-tree kernel modules from the radxa-pkg source"
DESCRIPTION = "Out-of-tree build of the vendor driver family, paired with \
the aic8800-firmware recipe: both pin the same radxa-pkg/aic8800 revision."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://aic8800_bsp/Makefile;md5=c982e4f81b09d48bc3076fd373c57039"

inherit module

# The vendor Makefile hardcodes host paths; command-line variables point
# the nested make at the cross kernel in the sysroot.
EXTRA_OEMAKE = "KDIR=${STAGING_KERNEL_DIR} ARCH=arm64 CROSS_COMPILE=${TARGET_PREFIX}"

# Pin main HEAD carrying the SDIO firmware-path fix series (2026-09-01);
# release snapshots load SDIO firmware from the wrong directory.
SRC_URI = "git://github.com/radxa-pkg/aic8800.git;protocol=https;nobranch=1;subpath=src/SDIO/driver_fw/driver/aic8800 \
           file://0001-fix-sdio-firmware-path.patch \
           file://0002-fix-sdio-per-chip-firmware-path.patch \
           file://0003-quiet-default-loglevel.patch \
           file://0004-fix-vmalloc-include.patch \
           "
SRCREV = "516e3b087763d80c44f5e3b6d2dd63e0d925c91d"

# The fetcher unpacks the subpath into ${UNPACKDIR}/aic8800.
S = "${UNPACKDIR}/aic8800"

# Upstream module names so udev modalias autoload picks the modules up.
RDEPENDS:${PN} += "aic8800-firmware"
RPROVIDES:${PN} += "kernel-module-aic8800-fdrv kernel-module-aic8800-bsp kernel-module-aic8800-btlpm"

COMPATIBLE_MACHINE = "^recomputer-"

# No modules_install upstream (bare copy + host depmod), so install to
# extra/ for kmod on the target.
do_install() {
    install -d ${D}${nonarch_base_libdir}/modules/${KERNEL_VERSION}/extra
    install -m 0644 ${S}/aic8800_bsp/aic8800_bsp.ko \
        ${S}/aic8800_fdrv/aic8800_fdrv.ko \
        ${S}/aic8800_btlpm/aic8800_btlpm.ko \
        ${D}${nonarch_base_libdir}/modules/${KERNEL_VERSION}/extra/
}
