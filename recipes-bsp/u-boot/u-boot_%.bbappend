FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# Rockchip v5 lineage (U-Boot 2025.04 base + vendor commits); patch-set
# provenance and numbering notes live in docs/6.12_Update_README.md.
SRC_URI = "git://github.com/rockchip-linux/u-boot.git;protocol=https;nobranch=1"
SRCREV = "18e35f2e75dd2c97c704c8a52ee9bffeef239165"
LIC_FILES_CHKSUM = "file://Licenses/README;md5=2ca5f2c35c8cc335f0a19756634782f1"

SRC_URI:append = " \
    file://0001-mac-from-eeprom.patch \
    file://0003-rockchip-select-binman-when-spl-enabled.patch \
    file://0004-dts-keep-the-control-dtb-unstripped.patch \
    file://0005-image-board-accept-zero-terminated-script-size-table.patch \
    file://0006-rockchip-boot-targets-production-order.patch \
    file://0007-part-guard-by-name-scan-against-null-get_info.patch \
    file://0008-rockchip-bootdev-anchor-env-to-OS-boot-disk.patch \
    file://0009-mmc-dw_mmc-fix-the-rk3576-spl-sd-fit-load.patch \
    file://0010-rockchip-rk3588-default-sys-config-name.patch \
    file://0011-rockchip-rk3588-fix-fdtoverlay-addr-collision.patch \
    file://0012-rockchip-dtsi-declare-pcie2x1l1-before-pcie3x4.patch \
    file://0013-pxe-expand-fdt-and-fdtoverlays-macros.patch \
    file://0014-seeed-eeprom-dtb-select-env.patch \
    file://0015-binman-use-importlib-resources.patch \
    file://${MACHINE}_defconfig \
    file://${MACHINE}-usbplug_defconfig \
    file://${RK_SOC_FAMILY}-${MACHINE}.dts \
    file://${RK_SOC_FAMILY}-${MACHINE}-u-boot.dtsi \
"
SRC_URI:append:rk3588 = " \
    file://rk3588-maskrom.ini \
"

# Firmware and the boot_merger tool come from the pinned official rkbin
# recipe; the build consumes them from fixed names in the deploy dir.
BL31 = "${DEPLOY_DIR_IMAGE}/bl31-${RK_SOC_FAMILY}.elf"
ROCKCHIP_TPL = "${DEPLOY_DIR_IMAGE}/ddr-${RK_SOC_FAMILY}.bin"
# Passed as make vars: the v5 binman invocation consumes them via
# -a atf-bl31-path / -a rockchip-tpl-path.
UBOOT_MAKE_OPTS = "BL31=${BL31} ROCKCHIP_TPL=${ROCKCHIP_TPL}"
RK_BOOT_MERGER = "${DEPLOY_DIR_IMAGE}/boot_merger"
RK_USBPLUG = "${WORKDIR}/usbplug-build/usbplug.bin"
do_compile[depends] += "rockchip-rkbin:do_deploy"
# The v5-era binman still imports pkg_resources (dropped in newer trees).
DEPENDS:append = " parted-native python3-setuptools-native"

# Board files live in the v5 devicetree-rebasing layout: the SoC dts goes to
# dts/upstream and the -u-boot.dtsi overlay is picked up automatically from
# arch/arm/dts by file-name match.
do_configure:prepend() {
    install -Dm0644 ${UNPACKDIR}/${MACHINE}_defconfig \
        ${S}/configs/${UBOOT_MACHINE}
    install -Dm0644 ${UNPACKDIR}/${MACHINE}-usbplug_defconfig \
        ${S}/configs/${MACHINE}-usbplug_defconfig
    install -Dm0644 ${UNPACKDIR}/${RK_SOC_FAMILY}-${MACHINE}.dts \
        ${S}/dts/upstream/src/arm64/rockchip/${RK_SOC_FAMILY}-${MACHINE}.dts
    install -Dm0644 ${UNPACKDIR}/${RK_SOC_FAMILY}-${MACHINE}-u-boot.dtsi \
        ${S}/arch/arm/dts/${RK_SOC_FAMILY}-${MACHINE}-u-boot.dtsi
    if [ -n "${UBOOT_EXTRA_CONFIG}" ] && [ -f "${UBOOT_EXTRA_CONFIG}" ]; then
        cat "${UBOOT_EXTRA_CONFIG}" >> ${S}/configs/${UBOOT_MACHINE}
    fi
    if [ -f "${UNPACKDIR}/rk3588-maskrom.ini" ]; then
        install -Dm0644 ${UNPACKDIR}/rk3588-maskrom.ini ${B}/rk3588-maskrom.ini
    fi
}

do_compile:prepend() {
    # Tree-wide -Werror strip: the vendor SPL carries warnings the validated
    # reference build strips too; keep -Werror=date-time intact.
    sed -i -e 's/[[:space:]]*-Werror[[:space:]]*$//' \
        -e 's/[[:space:]]*-Werror[[:space:]]/ /g' \
        ${S}/Makefile ${S}/scripts/Makefile.build
}

# Source-built maskrom usbplug: the prebuilt blobs lack the board NOR
# (ZBIT JEDEC ids) support.
build_usbplug() {
    USBPLUG_BUILD=${WORKDIR}/usbplug-build
    mkdir -p ${USBPLUG_BUILD}
    oe_runmake -C ${S} O=${USBPLUG_BUILD} ARCH=arm ${MACHINE}-usbplug_defconfig
    oe_runmake -C ${S} O=${USBPLUG_BUILD} ARCH=arm olddefconfig
    oe_runmake -C ${S} O=${USBPLUG_BUILD} ARCH=arm
    [ -f "${RK_USBPLUG}" ] || bbfatal "usbplug build did not produce ${RK_USBPLUG}"
}

# Production parted-GPT SPI image: idbloader at sector 64, FIT at sector
# 16384, same map as seeed-rockchip-sd.wks.  Must run after the per-SoC
# loader step.
build_spi_image() {
    truncate -s 16M ${B}/rkspi_loader.img
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img mklabel gpt
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img unit s mkpart idbloader 64 7167
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img unit s mkpart vnvm 7168 7679
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img unit s mkpart reserved_space 7680 8063
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img unit s mkpart reserved1 8064 8127
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img unit s mkpart uboot_env 8128 8191
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img unit s mkpart reserved2 8192 16383
    ${STAGING_SBINDIR_NATIVE}/parted -s ${B}/rkspi_loader.img unit s mkpart uboot 16384 32734
    dd if=${B}/idbloader.img of=${B}/rkspi_loader.img bs=512 seek=64 conv=notrunc
    dd if=${B}/u-boot.itb of=${B}/rkspi_loader.img bs=512 seek=16384 conv=notrunc
}

# RK3576: three-segment NEWIDB loader (boost + DDR + SPL) via the official
# RKBOOT ini; one boot_merger run yields idbloader.img and the maskrom loader.
build_rk3576_loader() {
    if [ ! -x "${RK_BOOT_MERGER}" ]; then
        bbfatal "Missing rk3576 boot_merger: ${RK_BOOT_MERGER}"
    fi
    install -Dm0644 ${DEPLOY_DIR_IMAGE}/RK3576MINIALL_V5.ini ${B}/rk3576-v5.ini
    sed -i \
        -e "s|FlashBoost=.*$|FlashBoost=${DEPLOY_DIR_IMAGE}/boost-rk3576.bin|" \
        -e "s|FlashData=.*$|FlashData=${ROCKCHIP_TPL}|" \
        -e "s|FlashBoot=.*$|FlashBoot=${B}/spl/u-boot-spl.bin|" \
        -e "s|Path1=.*rk3576_ddr.*$|Path1=${ROCKCHIP_TPL}|" \
        -e "s|Path1=.*rk3576_usbplug.*$|Path1=${RK_USBPLUG}|" \
        -e "s|^PATH=.*$|PATH=spl_loader_maskrom.bin|" \
        -e "s|^IDB_PATH=.*$|IDB_PATH=idbloader.img|" \
        ${B}/rk3576-v5.ini
    cp ${RK_BOOT_MERGER} ${B}/boot_merger
    (cd ${B} && ./boot_merger rk3576-v5.ini)
    [ -f ${B}/idbloader.img ] || bbfatal "boot_merger produced no idbloader.img"
    [ -f ${B}/spl_loader_maskrom.bin ] || bbfatal "boot_merger produced no spl_loader_maskrom.bin"
}

# RK3588: idbloader via mkimage rksd (DDR blob + SPL; the ini has no
# CREATE_IDB), maskrom loader via the boot_merger ini template.
build_rk3588_loader() {
    ${B}/tools/mkimage -n rk3588 -T rksd \
        -d ${ROCKCHIP_TPL}:${B}/spl/u-boot-spl.bin \
        ${B}/idbloader.img
    if [ ! -x "${RK_BOOT_MERGER}" ]; then
        bbfatal "Missing rk3588 boot_merger: ${RK_BOOT_MERGER}"
    fi
    sed -i \
        -e "s|__DDR_PATH__|${ROCKCHIP_TPL}|g" \
        -e "s|__USBPLUG_PATH__|${RK_USBPLUG}|g" \
        -e "s|__SPL_PATH__|${B}/spl/u-boot-spl.bin|g" \
        ${B}/rk3588-maskrom.ini
    cp ${RK_BOOT_MERGER} ${B}/boot_merger
    (cd ${B} && ./boot_merger rk3588-maskrom.ini)
    install -Dm0644 ${B}/rk3588_spl_loader.bin ${B}/spl_loader_maskrom.bin
}

do_compile:append:rk3576() {
    build_usbplug
    build_rk3576_loader
    build_spi_image
}

do_compile:append:rk3588() {
    build_usbplug
    build_rk3588_loader
    build_spi_image
}

do_deploy:append() {
    install -m0644 ${B}/spl_loader_maskrom.bin \
        ${DEPLOY_DIR_IMAGE}/spl_loader_maskrom.bin
    install -m0644 ${B}/rkspi_loader.img \
        ${DEPLOY_DIR_IMAGE}/rkspi_loader.img
    # Deploy both raw Rockchip boot-chain components as unversioned artifacts.
    install -m0644 ${B}/idbloader.img \
        ${DEPLOY_DIR_IMAGE}/idbloader.img
    install -m0644 ${B}/u-boot.itb \
        ${DEPLOY_DIR_IMAGE}/u-boot.itb
}
