# P9-T2: ojacaj mount opcije u fstab-u
do_install:append() {
    sed -i -e 's|^\(tmpfs[[:space:]]\+/var/volatile[[:space:]]\+tmpfs[[:space:]]\+\)defaults|\1defaults,noexec,nosuid,nodev|' ${D}${sysconfdir}/fstab
    sed -i -e 's|^\(proc[[:space:]]\+/proc[[:space:]]\+proc[[:space:]]\+\)defaults|\1defaults,hidepid=2|' ${D}${sysconfdir}/fstab
}

# P11-T2: A/B support partitions. Mount points must exist in the read-only
# rootfs; fstab is written here (not by wic) so it gets a proper SELinux label.
do_install:append() {
    install -d ${D}/uboot ${D}/data
    printf '/dev/vda1\t/uboot\tvfat\tdefaults,nosuid,nodev,noexec\t0\t0\n' >> ${D}${sysconfdir}/fstab
    printf '/dev/vda4\t/data\text4\tdefaults,nosuid,nodev,noexec\t0\t2\n' >> ${D}${sysconfdir}/fstab
}
FILES:${PN} += "/uboot /data"
