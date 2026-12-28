DESCRIPTION = "Rockchip firmware and tool binaries from the official rkbin repository"
LICENSE = "Proprietary"
LIC_FILES_CHKSUM = "file://LICENSE;md5=e1d83c54b4e0b5e550769dd04f092f6c"

inherit deploy

# Official master at the revision the validated boot chain came from; blobs
# are picked by exact filename, so a pin move must touch those lines
# explicitly and revalidate on board.
SRC_URI = "git://github.com/rockchip-linux/rkbin.git;protocol=https;nobranch=1"
SRCREV = "3e288fe814e059dd06833495f845cab04ac20a5c"

PROVIDES += "trusted-firmware-a optee-os"
INHIBIT_DEFAULT_DEPS = "1"
PACKAGE_ARCH = "${MACHINE_ARCH}"
COMPATIBLE_MACHINE = "^recomputer-"

PACKAGES = "${PN}"
ALLOW_EMPTY:${PN} = "1"

do_install() {
    :
}

do_deploy() {
    install -Dm0644 ${S}/bin/rk35/rk3588_bl31_v1.56.elf \
        ${DEPLOYDIR}/bl31-rk3588.elf
    install -Dm0644 ${S}/bin/rk35/rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.24.bin \
        ${DEPLOYDIR}/ddr-rk3588.bin
    install -Dm0644 ${S}/bin/rk35/rk3576_bl31_v1.25.elf \
        ${DEPLOYDIR}/bl31-rk3576.elf
    install -Dm0644 ${S}/bin/rk35/rk3576_ddr_lp4_2112MHz_lp5_2736MHz_v1.13.bin \
        ${DEPLOYDIR}/ddr-rk3576.bin
    # RK3576 loader chain: the SRAM "boost" stage ahead of DDR init and SPL
    # in the three-segment NEWIDB idblock.
    install -Dm0644 ${S}/bin/rk35/rk3576_boost_v1.03.bin \
        ${DEPLOYDIR}/boost-rk3576.bin
    # Loader assembly inputs for the u-boot recipe: the official v5 ini
    # (RKBOOT/ layout) and the host-side boot_merger tool.
    install -Dm0644 ${S}/RKBOOT/RK3576MINIALL_V5.ini \
        ${DEPLOYDIR}/RK3576MINIALL_V5.ini
    install -Dm0755 ${S}/tools/boot_merger ${DEPLOYDIR}/boot_merger
}

addtask deploy after do_install
