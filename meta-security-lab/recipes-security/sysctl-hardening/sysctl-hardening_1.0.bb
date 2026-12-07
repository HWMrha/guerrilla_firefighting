SUMMARY = "Phase 8/9 kernel+userspace sysctl hardening drop-ins + boot-time apply"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"
SRC_URI = "file://90-kernel-hardening.conf \
           file://91-userspace-hardening.conf \
           file://sysctl-hardening"
S = "${WORKDIR}"
inherit update-rc.d
INITSCRIPT_NAME = "sysctl-hardening"
INITSCRIPT_PARAMS = "start 40 S ."
do_install() {
    install -d ${D}${sysconfdir}/sysctl.d
    install -m 0644 ${WORKDIR}/90-kernel-hardening.conf ${D}${sysconfdir}/sysctl.d/90-kernel-hardening.conf
    install -m 0644 ${WORKDIR}/91-userspace-hardening.conf ${D}${sysconfdir}/sysctl.d/91-userspace-hardening.conf
    install -d ${D}${sysconfdir}/init.d
    install -m 0755 ${WORKDIR}/sysctl-hardening ${D}${sysconfdir}/init.d/sysctl-hardening
}
FILES:${PN} = "${sysconfdir}/sysctl.d/90-kernel-hardening.conf \
               ${sysconfdir}/sysctl.d/91-userspace-hardening.conf \
               ${sysconfdir}/init.d/sysctl-hardening"
RDEPENDS:${PN} = "procps"
