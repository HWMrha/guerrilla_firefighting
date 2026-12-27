SUMMARY = "Normal-world client for the CurrentEL OP-TEE test TA"
DESCRIPTION = "Invokes the CurrentEL test Trusted Application through the OP-TEE Client API"
LICENSE = "CLOSED"

SRC_URI = "file://currentel_ca.c"

S = "${WORKDIR}"

DEPENDS = "optee-client"

inherit pkgconfig

do_compile() {
    ${CC} ${CFLAGS} ${LDFLAGS} \
        `pkg-config --cflags libteec` \
        ${S}/currentel_ca.c \
        -o currentel-ca \
        `pkg-config --libs libteec`
}

do_install() {
    install -d ${D}${bindir}
    install -m 0755 ${S}/currentel-ca ${D}${bindir}/currentel-ca
}

FILES:${PN} += "${bindir}/currentel-ca"
