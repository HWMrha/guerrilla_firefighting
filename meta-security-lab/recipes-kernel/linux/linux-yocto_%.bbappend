# Phase 8: KSPP kernel hardening fragment.
FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"
SRC_URI += "file://hardening.cfg"
