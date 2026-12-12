SUMMARY = "Initial U-Boot environment image (uboot.env) for the uboot partition"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

DEPENDS = "u-boot-tools-native"
do_compile[depends] += "u-boot:do_deploy"

inherit deploy nopackages
PACKAGE_ARCH = "${MACHINE_ARCH}"
S = "${WORKDIR}"

# Must match CONFIG_ENV_SIZE (ab-env.cfg) and /etc/fw_env.config
UBOOT_ENV_SIZE = "0x4000"

do_compile() {
    mkenvimage -s ${UBOOT_ENV_SIZE} -o ${B}/uboot.env ${DEPLOY_DIR_IMAGE}/u-boot-initial-env
}

do_deploy() {
    install -m 0644 ${B}/uboot.env ${DEPLOYDIR}/uboot.env
}
addtask deploy after do_compile before do_build
