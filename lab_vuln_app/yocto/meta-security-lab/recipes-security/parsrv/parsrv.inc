SUMMARY = "parsrv — length-prefixed record parser (security lab target)"
DESCRIPTION = "Phase 6/7 lab. Two variants: a vulnerable parser and a \
source-hardened one, to compare 'fix in code' vs 'fix with toolchain flags'."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://protocol.h"
S = "${WORKDIR}"

# SRCFILE and BIN are set by each .bb
do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} ${S}/${SRCFILE} -o ${S}/${BIN}
}
do_install() {
    install -d ${D}${bindir}
    install -m 0755 ${S}/${BIN} ${D}${bindir}/${BIN}
}
