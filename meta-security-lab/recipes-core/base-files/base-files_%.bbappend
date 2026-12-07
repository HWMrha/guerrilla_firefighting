# P9-T2: ojacaj mount opcije u fstab-u
do_install:append() {
    sed -i -e 's|^\(tmpfs[[:space:]]\+/var/volatile[[:space:]]\+tmpfs[[:space:]]\+\)defaults|\1defaults,noexec,nosuid,nodev|' ${D}${sysconfdir}/fstab
    sed -i -e 's|^\(proc[[:space:]]\+/proc[[:space:]]\+proc[[:space:]]\+\)defaults|\1defaults,hidepid=2|' ${D}${sysconfdir}/fstab
}
