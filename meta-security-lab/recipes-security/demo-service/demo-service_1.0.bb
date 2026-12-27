SUMMARY = "P10 demo service: baseline + hardened units + W^X test"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"
SRC_URI = "file://demo-daemon.c \
           file://wx_test.c \
           file://demo-baseline.service \
           file://demo-hardened.service"
S = "${WORKDIR}"
inherit systemd
SYSTEMD_SERVICE:${PN} = "demo-hardened.service"
SYSTEMD_AUTO_ENABLE = "enable"
do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} -o demo-daemon ${WORKDIR}/demo-daemon.c
    ${CC} ${CFLAGS} ${LDFLAGS} -o wx-test ${WORKDIR}/wx_test.c
}
do_install() {
    install -d ${D}${bindir}
    install -m 0755 demo-daemon ${D}${bindir}/demo-daemon
    install -m 0755 wx-test ${D}${bindir}/wx-test
    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${WORKDIR}/demo-baseline.service ${D}${systemd_system_unitdir}/
    install -m 0644 ${WORKDIR}/demo-hardened.service ${D}${systemd_system_unitdir}/
}
FILES:${PN} += "${systemd_system_unitdir}/demo-baseline.service \
                ${systemd_system_unitdir}/demo-hardened.service"
