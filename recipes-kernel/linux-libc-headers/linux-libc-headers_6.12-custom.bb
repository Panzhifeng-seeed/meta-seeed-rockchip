# Vendor uapi headers (rk-isp* ABI) from the same rk-6.12 tree the kernel
# builds; mirrors meta-rockchip's 6.1-custom, selected via
# PREFERRED_VERSION_linux-libc-headers = "6.12-custom%".

require recipes-kernel/linux-libc-headers/linux-libc-headers.inc

SRCREV = "45cea72b744f9143fc6195e1195eadc7c5b40fa7"
SRC_URI = "git://github.com/armbian/linux-rockchip.git;protocol=https;branch=rk-6.12-rkr1.1;destsuffix=${BP}"

# Reset to the original value
S = "${UNPACKDIR}/${BP}"

LIC_FILES_CHKSUM = "file://COPYING;md5=6bc538ed5bd9a7fc9398086aedcd7e46"
