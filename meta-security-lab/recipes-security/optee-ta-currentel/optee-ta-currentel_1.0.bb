
SUMMARY = "OP-TEE Trusted Application to test CurrentEL access"
DESCRIPTION = "Tests whether a user-mode Trusted Application can read the CurrentEL system register"
LICENSE = "CLOSED"

DEPENDS = "optee-os-tadevkit"

require recipes-security/optee/optee.inc

SRC_URI = "file://currentel_ta.c \
           file://currentel_ta.h \
           file://user_ta_header_defines.h \
           file://Makefile \
           file://sub.mk \
          "

S = "${WORKDIR}"
export CRYPTOGRAPHY_OPENSSL_NO_LEGACY = "1"
B = "${WORKDIR}/build"

EXTRA_OEMAKE += "TA_DEV_KIT_DIR=${TA_DEV_KIT_DIR} \
                 CROSS_COMPILE=${HOST_PREFIX} \
                 CROSS_COMPILE64=${HOST_PREFIX} \
                 CROSS_COMPILE_ta_arm64=${HOST_PREFIX} \
                 COMPILER=gcc \
                 O=${B} \
                "

do_compile[cleandirs] = "${B}"

do_compile() {
    oe_runmake -C ${S}
}

do_install() {
    install -d ${D}${nonarch_base_libdir}/optee_armtz
    install -m 0444 ${B}/8aaaf200-2450-11e4-abe2-0002a5d5c51b.ta \
        ${D}${nonarch_base_libdir}/optee_armtz/
}

FILES:${PN} += "${nonarch_base_libdir}/optee_armtz/8aaaf200-2450-11e4-abe2-0002a5d5c51b.ta"

PACKAGE_ARCH = "${MACHINE_ARCH}"

