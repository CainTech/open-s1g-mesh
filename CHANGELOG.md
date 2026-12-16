# Changelog

## 1.0.1 (2026-12-16)
- New optional **home node** add-on (`home-node/`): OpenTAKServer in Docker, MediaMTX video with TAK
  logins, TAK <-> Meshtastic gateway (private and public channels), ATAK map and weather radar packages,
  nftables firewall with automatic undo, chrony. See [home-node/README.md](home-node/README.md).
- `mesh-up.sh` stops with a clear message when `BATMAN_ALGO=BATMAN_V` but the kernel's batman-adv lacks it
  (Ubuntu's kernels); see docs/TROUBLESHOOTING.md.
- `VERSION` file.

## 1.0.0
- First public release: 802.11s + BATMAN-adv S1G mesh for Ubuntu and Raspberry Pi OS.
