DESCRIPTION = "Signed RAUC update bundle for the rootfs A/B slots"
LICENSE = "MIT"

inherit bundle

RAUC_BUNDLE_COMPATIBLE = "guerrilla-qemuarm64"
RAUC_BUNDLE_VERSION = "v1"
RAUC_BUNDLE_DESCRIPTION = "core-image-base rootfs"
RAUC_BUNDLE_FORMAT = "verity"

RAUC_BUNDLE_SLOTS = "rootfs"
RAUC_SLOT_rootfs = "core-image-base"
RAUC_SLOT_rootfs[fstype] = "ext4"

# Keys live outside the layer (pki/ is gitignored)
RAUC_KEY_FILE = "${TOPDIR}/../pki/rauc/private/rauc-signer.key.pem"
RAUC_CERT_FILE = "${TOPDIR}/../pki/rauc/rauc-signer.crt.pem"
