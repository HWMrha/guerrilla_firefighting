SUMMARY = "Signed FIT (kernel + DTB) installed as /boot/fitImage on each rootfs slot"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

# Same .its and kernel DTB as Phase 4
FILESEXTRAPATHS:prepend := "${THISDIR}/../../../phase4:"
SRC_URI = "file://qemu-virt.its file://virt.dtb"
S = "${WORKDIR}"
B = "${WORKDIR}/build"

DEPENDS = "u-boot-tools-native dtc-native"
do_compile[depends] += "virtual/kernel:do_deploy"
PACKAGE_ARCH = "${MACHINE_ARCH}"

# Phase 4 signing key; build/ is gitignored, the key never enters the layer
FIT_KEYDIR ?= "${TOPDIR}/phase4/p4/keys"

do_compile() {
    cp ${DEPLOY_DIR_IMAGE}/Image ${B}/Image
    cp ${WORKDIR}/virt.dtb ${WORKDIR}/qemu-virt.its ${B}/
    mkimage -f ${B}/qemu-virt.its -k ${FIT_KEYDIR} ${B}/fitImage
    fdtget -t bx ${B}/fitImage /configurations/conf-1/signature-1 value >/dev/null
}

do_install() {
    install -Dm0644 ${B}/fitImage ${D}/boot/fitImage
}
FILES:${PN} = "/boot/fitImage"
