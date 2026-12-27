FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI:append:qemuarm64-secureboot = " file://fit-signature.cfg file://ab-env.cfg file://ab-boot.env file://0001-ab-env-flags.patch"

# CONFIG_DEFAULT_ENV_FILE is a relative path; make it resolvable from source and build dir
do_configure:prepend:qemuarm64-secureboot() {
    cp ${WORKDIR}/ab-boot.env ${S}/ab-boot.env
    mkdir -p ${B} && cp ${WORKDIR}/ab-boot.env ${B}/ab-boot.env
}

# CONFIG_USE_DEFAULT_ENV_FILE: U-Boot's Makefile turns ab-boot.env into C with xxd
DEPENDS:append:qemuarm64-secureboot = " xxd-native"
