# Phase 5: PKCS#11 on OP-TEE.
#   optee-os-ta  PKCS#11 TA (fd02c9da-...) loaded from /lib/optee_armtz via tee-supplicant
#   opensc       pkcs11-tool
#   libp11       OpenSSL pkcs11 engine (P5-T3)
# libckteec, the PKCS#11 library that talks to the TA, comes with optee-client.
IMAGE_INSTALL:append = " optee-os-ta opensc libp11"
IMAGE_INSTALL:append = " sysctl-hardening"
