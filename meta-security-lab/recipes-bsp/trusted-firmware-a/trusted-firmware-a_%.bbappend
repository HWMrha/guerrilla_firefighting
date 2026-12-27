FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI:append = " file://0001-bl31-log-el-security-state.patch"

TFA_P3_KEYS_DIR = "/home/luka/.local/share/guerrilla-firefighting/keys/tfa-p3"

EXTRA_OEMAKE:append = " \
    TRUSTED_BOARD_BOOT=1 \
    GENERATE_COT=1 \
    CREATE_KEYS=0 \
    ROT_KEY=${TFA_P3_KEYS_DIR}/rot_key.pem \
    TRUSTED_WORLD_KEY=${TFA_P3_KEYS_DIR}/trusted_world_key.pem \
    NON_TRUSTED_WORLD_KEY=${TFA_P3_KEYS_DIR}/non_trusted_world_key.pem \
    BL31_KEY=${TFA_P3_KEYS_DIR}/bl31_key.pem \
    BL32_KEY=${TFA_P3_KEYS_DIR}/bl32_key.pem \
    BL33_KEY=${TFA_P3_KEYS_DIR}/bl33_key.pem \
"

# Enable the mbed TLS source required by TF-A Trusted Board Boot.
TFA_MBEDTLS = "1"

SRC_URI:append = " file://0002-cert-create-skip-unused-keys.patch"
