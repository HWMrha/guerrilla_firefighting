#!/usr/bin/env bash
# Networking for the emulated target. Two options:
#
# 1) SLIRP (user networking) — DEFAULT, no root, already wired into run.sh:
#      guest reaches the internet; host reaches guest via forwarded ports.
#      SSH:  ssh -p 2222 root@localhost
#      SCP:  scp -P 2222 file root@localhost:/tmp/
#    Nothing to set up. Use this unless you need the guest on your LAN.
#
# 2) TAP (bridged) — guest gets its own IP; needs root once per boot.
#    runqemu can manage this automatically:
#      runqemu qemuarm64-secureboot tap nographic
#    To do it by hand, create a tap owned by your user:
set -euo pipefail
TAP="${1:-tap0}"
USER_NAME="${USER}"
sudo ip tuntap add dev "${TAP}" mode tap user "${USER_NAME}"
sudo ip addr add 192.168.7.1/24 dev "${TAP}"
sudo ip link set "${TAP}" up
echo "tap ${TAP} up at 192.168.7.1/24; add to run.sh:"
echo "  -netdev tap,id=net0,ifname=${TAP},script=no,downscript=no"
echo "  (give the guest a 192.168.7.x address; then: ssh root@192.168.7.2)"
