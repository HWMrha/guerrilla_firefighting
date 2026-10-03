SUMMARY = "Smoke-test binary that proves the toolchain builds runnable targets"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://hello.c"
S = "${WORKDIR}"

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} hello.c -o smoke
}
do_install() {
    install -d ${D}${bindir}
    install -m 0755 smoke ${D}${bindir}/smoke
}
