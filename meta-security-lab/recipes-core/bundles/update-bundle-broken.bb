DESCRIPTION = "Validly signed RAUC bundle with an unbootable rootfs (rollback test)"
LICENSE = "MIT"

inherit bundle

RAUC_BUNDLE_COMPATIBLE = "guerrilla-qemuarm64"
RAUC_BUNDLE_VERSION = "v2-broken"
RAUC_BUNDLE_DESCRIPTION = "core-image-broken: kernel boots, no init"
RAUC_BUNDLE_FORMAT = "verity"

RAUC_BUNDLE_SLOTS = "rootfs"
RAUC_SLOT_rootfs = "core-image-broken"
RAUC_SLOT_rootfs[fstype] = "ext4"

RAUC_KEY_FILE = "${TOPDIR}/../pki/rauc/private/rauc-signer.key.pem"
RAUC_CERT_FILE = "${TOPDIR}/../pki/rauc/rauc-signer.crt.pem"
