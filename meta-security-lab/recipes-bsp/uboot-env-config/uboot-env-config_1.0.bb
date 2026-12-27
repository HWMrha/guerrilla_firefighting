SUMMARY = "fw_env.config for the U-Boot environment file on the uboot partition"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://fw_env.config"
S = "${WORKDIR}"

do_install() {
    install -Dm0644 ${WORKDIR}/fw_env.config ${D}${sysconfdir}/fw_env.config
}

RDEPENDS:${PN} = "libubootenv-bin"
