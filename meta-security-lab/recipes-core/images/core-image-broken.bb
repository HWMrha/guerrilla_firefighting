SUMMARY = "Signed but unbootable rootfs for the P11-T4 rollback test"
LICENSE = "MIT"

require recipes-core/images/core-image-minimal.bb

# Kernel + signed FIT are fine, so U-Boot boots it; userspace is not.
IMAGE_INSTALL:append = " signed-fit"
IMAGE_FSTYPES = "ext4"

ROOTFS_POSTPROCESS_COMMAND += "break_init;"
break_init() {
    rm -f ${IMAGE_ROOTFS}/sbin/init ${IMAGE_ROOTFS}/etc/init \
          ${IMAGE_ROOTFS}/bin/init ${IMAGE_ROOTFS}/bin/sh
}
