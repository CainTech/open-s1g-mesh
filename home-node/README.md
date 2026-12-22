# Home node add-on (optional)

The mesh part of open-s1g-mesh gives you `bat0` and nothing else. The **home node** add-on turns one
node, usually the one on your roof or mast with internet, into a small field server for
[ATAK](https://tak.gov) / iTAK / WinTAK phones and laptops:

| Part | What you get | Switch in `home-node.conf` |
|---|---|---|
| TAK server | [OpenTAKServer](https://github.com/brian7704/OpenTAKServer) in Docker: positions, chat, markers, data packages, web UI | `ENABLE_TAK` |
| Video | [MediaMTX](https://github.com/bluenviron/mediamtx): RTSP/RTMP/SRT/HLS/WebRTC streams, login = your TAK login | `ENABLE_MEDIAMTX` |
| Meshtastic gateway | Meshtastic nodes on the ATAK map; ATAK chat to a private channel; public chat only on request | `ENABLE_MESHTASTIC` |
| Maps | USGS satellite and topo, Esri satellite and streets, pushed to every phone | `ENABLE_MAPS` |
| Weather radar | US NEXRAD overlay for your area, refreshed every 5 minutes | `ENABLE_RADAR` |
| Firewall | nftables: LAN, the mesh and Tailscale in, everything else out, with an automatic undo | `ENABLE_FIREWALL` |
| Time | chrony with your servers (a GPS time server first, if you have one) | `ENABLE_TIME` |

Based on the author's working roof node, a **Raspberry Pi 5 (Raspberry Pi OS Trixie, 64-bit)** with a USB SSD.
**Tested in 1.0.3:** a fresh install from this README on that Pi 5 (with an MM8108 USB HaLow radio and a
XIAO ESP32-S3 Meshtastic radio) passed every step, including a reboot and a radio unplug. Phone enrolment was
not repeated in that test. It should also run on x86-64 Ubuntu 24.04 (untested). Every part is optional;
please open an issue if a step fails.

> Same rules as the mesh: **read [SAFETY-AND-REGULATORY.md](../SAFETY-AND-REGULATORY.md)**. The
> Meshtastic radio has its own region setting (`MESH_LORA_REGION`, no default). Not for life-safety use.

## Quick start

```bash
cd open-s1g-mesh
sudo ./home-node/install.sh                       # copies to /opt/s1g-home-node, config to /etc/s1g-home-node
sudo nano /etc/s1g-home-node/home-node.conf       # at least DATA_DIR and SERVER_ADDRESSES
sudo /opt/s1g-home-node/scripts/setup-all.sh      # 20-40 min on a Pi 5 (it builds the TAK server image)
```

If the firewall is enabled, `setup-all.sh` ends by asking you to confirm it from a **new** ssh session
within 2 minutes (`sudo /opt/s1g-home-node/scripts/70-firewall.sh --confirm`). If you can't get in,
wait: it removes itself.

Then:
- **Web UI:** `http://<address>:8080`, user `administrator`. The installer replaced the default password
  with a random one in `/etc/s1g-home-node/ots-admin-password.secret`. Read it once with `sudo cat`,
  log in, and change it.
- **Phones:** create a user per person in the web UI. In ATAK: Settings > Network > Servers > Add:
  `<address>`, SSL port 8089, tick **Use Authentication** and **Enroll for Client Certificate**, enter
  that user's login.
  The maps and radar install themselves when the phone connects.
- **Video:** stream to `rtsp://USER:PASS@<address>:8554/<name>` (any name). It shows in ATAK's video list.
- **Meshtastic:** plug the radio in, set `ENABLE_MESHTASTIC`, `MESH_LORA_REGION`, `MESHTASTIC_GATEWAY_IP`
  and (optionally) `MESH_PRIVATE_CHANNEL`, run `scripts/40-meshtastic.sh`, then once
  `tools/configure-radio.sh`. In ATAK, chat goes to the private channel; start a message with `pub `
  to also send it on the public channel. Your own radios need the private key from
  `/etc/s1g-home-node/private-channel.key`: share it only with people you trust.
  **Radio already has a private channel?** Before running `40-meshtastic.sh`, put that channel's key
  (base64, as `meshtastic --info` shows it) in `private-channel.key` (root, mode 600), and skip
  `configure-radio.sh`, so the TAK server and your radios use the same key.
- **Health:** `sudo /opt/s1g-home-node/scripts/home-status.sh`

Each `scripts/NN-*.sh` can be run on its own and again later; they keep what is already set up.

## Secrets

The scripts make their own passwords and keys and keep them in `/etc/s1g-home-node/` (root, mode 600).
They never print them, and nothing secret goes in `home-node.conf` or in this repository.

## Reaching it from outside

Use [Tailscale](https://tailscale.com) (or another VPN) and put the node's Tailscale address first in
`SERVER_ADDRESSES`. Don't forward the TAK ports from your router to the internet.
`OTS_PLAIN_COT=no` (the default) also closes port 8087, which has no login.

## Credits

[OpenTAKServer](https://github.com/brian7704/OpenTAKServer) and
[OpenTAKServer-Docker](https://github.com/brian7704/OpenTAKServer-Docker) (GPL-3.0, downloaded at setup,
not copied here), [MediaMTX](https://github.com/bluenviron/mediamtx) (MIT, downloaded at setup),
[tak-meshtastic-gateway](https://pypi.org/project/tak-meshtastic-gateway/) and the
[Meshtastic Python library](https://github.com/meshtastic/python), radar from the
[Iowa Environmental Mesonet](https://mesonet.agron.iastate.edu/), maps from USGS The National Map and
Esri (check their terms for your use). Not affiliated with or endorsed by any of them, or by the TAK
Product Center.
