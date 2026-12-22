# Changelog

## 1.0.3 (2026-12-22)
First fresh install of the home node add-on from the README, on a Raspberry Pi 5 (Pi OS Trixie Lite, 64-bit).
Every step now passes, including a reboot and a radio unplug; the "preview" note is removed. Fixes:
- README: install `git` first (Pi OS Lite has none).
- `home-node/install.sh` and `compose/entrypoint.sh` are executable.
- OpenTAKServer container: the `ots` user is uid 1024, matching the data folders, so it can write `/app/ots`.
- MediaMTX: the checksum check accepts the `*file` lines in MediaMTX's `checksums.sha256`.
- Meshtastic gateway: installs the build packages `lxml` needs where no wheel exists.
- Works around OpenTAKServer 1.8.x treating `OTS_MESHTASTIC_DOWNLINK_CHANNELS` as a list when adding channels.
- Firewall: `LAN_IFACE` takes several interfaces (e.g. `"eth0 wlan0"`), so a node on Wi-Fi isn't locked out.
- README: what to do when the radio already has a private channel.

## 1.0.2 (2026-12-21)
Home node Meshtastic gateway (`home-node/tools/tak-meshtastic-proxy`), from fixes on the author's roof node:
- **Reconnects after a USB reset.** The stock gateway's reconnect could fail for good (FileNotFoundError) and
  leave the gateway running but dead. It now exits on "connection lost" and systemd restarts it in 10 s.
- **Other Meshtastic radios on the ATAK map.** Positions the radio decodes over the air become neutral
  markers named from NODEINFO (at most once a minute per node, stale after 30 min). `MESH_MAP_NODES="no"`
  turns it off.
- **No echoes.** Packets that reach the radio via MQTT (the TAK server's own ATAK users sent to the mesh)
  are never mapped, so phones don't show up twice as "Meshtastic xxxx".

## 1.0.1 (2026-12-16)
- New optional **home node** add-on (`home-node/`): OpenTAKServer in Docker, MediaMTX video with TAK
  logins, TAK <-> Meshtastic gateway (private and public channels), ATAK map and weather radar packages,
  nftables firewall with automatic undo, chrony. See [home-node/README.md](home-node/README.md).
- `mesh-up.sh` stops with a clear message when `BATMAN_ALGO=BATMAN_V` but the kernel's batman-adv lacks it
  (Ubuntu's kernels); see docs/TROUBLESHOOTING.md.
- `VERSION` file.

## 1.0.0
- First public release: 802.11s + BATMAN-adv S1G mesh for Ubuntu and Raspberry Pi OS.
