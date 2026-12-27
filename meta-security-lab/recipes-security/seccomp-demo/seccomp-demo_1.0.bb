SUMMARY = "P9-T4 seccomp-filtered sample (raw BPF: allow file write, block execve)"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"
SRC_URI = "file://seccomp_demo.c"
S = "${WORKDIR}"
do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} -o seccomp_demo ${WORKDIR}/seccomp_demo.c
}
do_install() {
    install -d ${D}${bindir}
    install -m 0755 seccomp_demo ${D}${bindir}/seccomp_demo
}
