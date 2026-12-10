# Phase 5: PKCS#11 on OP-TEE.
#   optee-os-ta  PKCS#11 TA (fd02c9da-...) loaded from /lib/optee_armtz via tee-supplicant
#   opensc       pkcs11-tool
#   libp11       OpenSSL pkcs11 engine (P5-T3)
# libckteec, the PKCS#11 library that talks to the TA, comes with optee-client.
IMAGE_INSTALL:append = " optee-os-ta opensc libp11"
IMAGE_INSTALL:append = " sysctl-hardening"
IMAGE_FEATURES += "read-only-rootfs"

# P9-T3: minimizuj setuid povrsinu (root-only image) + alat za audit caps
IMAGE_INSTALL:append = " libcap-bin"

remove_unneeded_setuid() {
    for b in /bin/su.shadow /usr/bin/newgrp.shadow /bin/busybox.suid \
             /sbin/shutdown.sysvinit /sbin/halt.sysvinit; do
        if [ -e "${IMAGE_ROOTFS}$b" ]; then chmod u-s,g-s "${IMAGE_ROOTFS}$b"; fi
    done
    # dbus-daemon-launch-helper namerno OSTAJE (system D-Bus aktivacija)
    true
}
ROOTFS_POSTPROCESS_COMMAND += "remove_unneeded_setuid;"
IMAGE_INSTALL:append = " seccomp-demo"
IMAGE_INSTALL:append = " demo-service systemd-analyze"

# P10-T3: SELinux (build-time labeling za ro-rootfs; targeted policy)
inherit selinux-image
IMAGE_INSTALL:append = " packagegroup-core-selinux"
IMAGE_INSTALL:append = " tftp-demo"
