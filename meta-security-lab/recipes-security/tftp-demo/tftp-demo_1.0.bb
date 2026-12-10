SUMMARY = "TFTP server unit for SELinux enforcement demo"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://tftp-demo.service"
S = "${WORKDIR}"

inherit systemd
SYSTEMD_SERVICE:${PN} = "tftp-demo.service"
SYSTEMD_AUTO_ENABLE = "disable"

do_install() {
    install -Dm0644 ${WORKDIR}/tftp-demo.service ${D}${systemd_system_unitdir}/tftp-demo.service
}

RDEPENDS:${PN} = "tftp-hpa-server"
