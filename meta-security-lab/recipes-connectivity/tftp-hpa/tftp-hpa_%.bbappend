# Upstream socket/service bi zauzeo UDP 69; demo koristi tftp-demo.service
SYSTEMD_AUTO_ENABLE:tftp-hpa-server = "disable"

# refpolicy tftp.fc labelira /usr/sbin/in.tftpd kao tftpd_exec_t, ne in.tftpd-hpa
do_install:append() {
    mv ${D}${sbindir}/in.tftpd-hpa ${D}${sbindir}/in.tftpd
    ln -sf in.tftpd ${D}${sbindir}/in.tftpd-hpa
}
