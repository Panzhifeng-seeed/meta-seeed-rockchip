# Camera 3A stack for the reComputer Rockchip boards: the prebuilt
# camera-engine-rkaiq 6.0x32.0-1 debs from Seeed's APT repo, the same
# binaries the Armbian rk35xx 6.12 build installs (built from the
# deb_source tree with gcc-arm-10.3/glibc).  Consuming the debs directly
# keeps this layer bit-identical to the Armbian-validated userspace and
# skips the Yocto-toolchain build surface the source build needed (the
# _LARGEFILE64_SOURCE flag behind the mmap64 patch and the cmake sed
# fixes).  6.0x31+ needs the CAC mesh ioctl the 6.12 kernel provides.
#
# The matching deb per machine is extracted; dumpcam/rkaiq_tool_server
# are dropped for packaging parity with the source build, the stray
# usr/usr nesting is flattened and the Debian /lib systemd unit relocates
# under the usrmerge layout.

LICENSE = "Apache-2.0"
# Prebuilt debs carry no license text; verify against the standard text.
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"
# librkaiq.so NEEDs libdrm.so.2 (matches the deb's own Depends); the shlib
# auto-RDEPENDS pass does not fire for the prebuilt unversioned .so files,
# and wrynose packages the libdrm library under the "libdrm" name.
RDEPENDS:${PN} += "libdrm"

PACKAGE_ARCH = "${MACHINE_ARCH}"

PACKAGE_BEFORE_PN = "${PN}-server ${PN}-iqfiles"
RDEPENDS:${PN}-server = "${PN}"

# Both SoC variants are pinned by hash; do_install extracts the one the
# machine uses.  A future deb bump updates the URLs and hashes together.
RKAIQ_APT_POOL = "https://seeed-studio.github.io/seeed_armbian_extension/pool/main/c"

SRC_URI = " \
    ${RKAIQ_APT_POOL}/camera-engine-rkaiq-rk3576/camera-engine-rkaiq-rk3576_6.0x32.0-1_arm64.deb;name=rk3576;subdir=rk3576 \
    ${RKAIQ_APT_POOL}/camera-engine-rkaiq-rk3588/camera-engine-rkaiq-rk3588_6.0x32.0-1_arm64.deb;name=rk3588;subdir=rk3588 \
"
SRC_URI[rk3576.sha256sum] = "b8a7df7641f84a18a5327789df4b8a13756a352ac9062727ed7b4d162dcc76d8"
SRC_URI[rk3588.sha256sum] = "ac1b19ee05e27380fe77eba0f40ee91dddf4e6b08ac06e9cfbb1f7e65b89727c"

S = "${UNPACKDIR}"

inherit systemd

SYSTEMD_PACKAGES = "${PN}-server"
SYSTEMD_SERVICE:${PN}-server = "rkaiq_3A.service"
SYSTEMD_AUTO_ENABLE:${PN}-server = "enable"

do_install() {
    install -d ${D}

    # wrynose's unpack stage extracts the deb payload (etc/lib/usr) straight
    # into ${UNPACKDIR}; copy the machine's variant into ${D}.
    if [ "${RK_SOC_FAMILY}" = "rk3576" ]; then
        payload=${UNPACKDIR}/rk3576
    else
        payload=${UNPACKDIR}/rk3588
    fi
    cp -a ${payload}/etc ${payload}/lib ${payload}/usr ${D}/

    # Drop the tools the source build never shipped, flatten the stray
    # usr/usr nesting the deb carries and move the Debian /lib unit into
    # the usrmerge layout.
    rm -f ${D}${bindir}/dumpcam ${D}${bindir}/rkaiq_tool_server
    if [ -d ${D}/usr/usr ]; then
        cp -rp ${D}/usr/usr ${D}/
        rm -rf ${D}/usr/usr
    fi
    install -d ${D}${systemd_system_unitdir}
    mv ${D}/lib/systemd/system/rkaiq_3A.service ${D}${systemd_system_unitdir}/
    rm -rf ${D}/lib

    # The extracted payload carries the build user's uid; packaging QA
    # rejects files owned by an unknown user, so claim root.
    chown -R root:root ${D}
}

FILES:${PN}-server = " \
    ${bindir}/rkaiq_3A_server \
    ${systemd_system_unitdir}/rkaiq_3A.service \
    ${nonarch_libdir}/systemd/system-preset/98-rockchip-rkaiq-server.preset \
"
FILES:${PN}-iqfiles = "${sysconfdir}/iqfiles/"
FILES:${PN} = "${libdir} ${datadir}"
# The deb ships real (unversioned) .so files; keep them in ${PN} by
# stopping the default -dev glob (which precedes ${PN} in PACKAGES)
# from claiming them - otherwise the dev-elf/dev-deps QA checks fire.
FILES:${PN}-dev = "${includedir}"

# Prebuilt with Seeed's toolchain, not this build's flags.
INSANE_SKIP:${PN} += "ldflags"
INSANE_SKIP:${PN}-server += "ldflags"
