# Common definition for the Seeed reComputer vendor Linux kernel.

SUMMARY = "Seeed reComputer vendor Linux kernel (Armbian rk-6.12-rkr1.1)"
DESCRIPTION = "Linux 6.12 vendor kernel for the Seeed reComputer DevKits, \
taken from Armbian's linux-rockchip repository. The board DTS files and \
device tree overlays ship in the kernel tree itself; this layer only \
composes the kernel configuration."
SECTION = "kernel"
LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://COPYING;md5=6bc538ed5bd9a7fc9398086aedcd7e46"

inherit kernel
inherit kernel-yocto

COMPATIBLE_MACHINE = "^recomputer-"

# Armbian's vendor branch for all rk35xx SoCs; the reComputer board
# DTS/overlays and 6.12 API adaptations are merged upstream here.
SRC_URI = "git://github.com/armbian/linux-rockchip.git;protocol=https;branch=rk-6.12-rkr1.1 \
    file://rk35xx-vendor-next.cfg \
"
SRCREV = "45cea72b744f9143fc6195e1195eadc7c5b40fa7"

PV = "6.12+armbian-rkr1.1"
KERNEL_VERSION_SANITY_SKIP = "1"

# Kernel configuration mirrors Armbian: armbian_defconfig plus the single
# shared rk35xx vendor fragment.
# KCONFIG_MODE must stay alldefconfig (allnoconfig fallback silences TTY).
KBUILD_DEFCONFIG = "armbian_defconfig"
KCONFIG_MODE = "alldefconfig"
KERNEL_IMAGETYPE = "Image"

# Wrynose's buildpaths QA scans these generated sources, which embed the
# absolute kernel-source path; rewrite it so linux-*-src stays relocatable.
do_compile:append() {
    for generated in \
        ${B}/drivers/tty/vt/consolemap_deftbl.c \
        ${B}/lib/oid_registry_data.c; do
        if [ -f "${generated}" ]; then
            sed -i "s#${TMPDIR}#<yocto-tmpdir>#g" "${generated}"
        fi
    done
}

do_compile_kernelmodules:append() {
    for generated in \
        ${B}/drivers/tty/vt/consolemap_deftbl.c \
        ${B}/lib/oid_registry_data.c; do
        if [ -f "${generated}" ]; then
            sed -i "s#${TMPDIR}#<yocto-tmpdir>#g" "${generated}"
        fi
    done
}

# kernel-yocto's scc never creates ${S}/.kernel-meta (including cfg/), and
# do_kernel_metadata/do_kernel_configme fail without it; mkdir -p ahead.
do_kernel_metadata:prepend() {
    mkdir -p ${S}/.kernel-meta ${S}/.kernel-meta/cfg
}

do_kernel_configme:prepend() {
    mkdir -p ${S}/.kernel-meta ${S}/.kernel-meta/cfg
}

# Install the uboot-extlinux-config class output where U-Boot's distro boot
# expects it; the kernel package owns /boot, so claim the directory.  Panthor
# (RK3588, panthor-gpu overlay) needs the CSF firmware committed in the tree.
do_install:append() {
    install -d ${D}/boot/extlinux
    install -m 0644 ${B}/extlinux.conf ${D}/boot/extlinux/extlinux.conf
    install -d ${D}${nonarch_base_libdir}/firmware/arm/mali/arch10.8
    install -m 0644 ${S}/drivers/gpu/arm/bifrost/mali_csffw.bin \
        ${D}${nonarch_base_libdir}/firmware/arm/mali/arch10.8/mali_csffw.bin
}
# The CSF firmware rides kernel-modules: the balena images pull
# kernel-modules (MACHINE_EXTRA_RRECOMMENDS) but not the base kernel
# package, so a FILES under ${KERNEL_PACKAGE_NAME} never reaches them.
FILES:${KERNEL_PACKAGE_NAME} += "/boot/extlinux"
FILES:${KERNEL_PACKAGE_NAME}-modules += "${nonarch_base_libdir}/firmware/arm/mali"
