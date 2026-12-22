# open-s1g-mesh

A self-healing **IEEE 802.11ah (sub-1 GHz, "S1G")** mesh for stock **Ubuntu** and **Raspberry Pi
OS**, using Morse Micro radios: every node is an **802.11s mesh point**, and
**B.A.T.M.A.N. advanced** (`bat0`) does the multi-hop routing on top. Shell scripts, one config
file, no daemons of its own.

It does the mesh and nothing else. You get a `bat0` interface that reaches every node; what you run
over it (addressing, DHCP, bridges, firewalls, access points, apps) is up to you.

Optional: the **[home node add-on](home-node/README.md)** turns one node into a field server for ATAK
phones (TAK server, video, Meshtastic gateway, maps, weather radar).

> **Read [SAFETY-AND-REGULATORY.md](SAFETY-AND-REGULATORY.md) before you power on a radio.**
> Sub-GHz rules differ by country. This project ships **no default region and no default
> channel**, and refuses to start until you set them. **You, the operator, are responsible for
> legal operation where you are**, including the module, the antenna and any amplifier.
> Not for life-safety or critical infrastructure. No warranty (GPL sections 11-12).

Built and run in the field by CainTech on Raspberry Pi 5 nodes and an x86 Ubuntu mini PC with
Gateworks GW16167 (Morse Micro MM8108) radios. CainTech publishes it to help S1G mesh
networking move forward.

As far as we know, this is the first public project to run a Morse Micro 802.11s mesh with
BATMAN-adv on **stock Ubuntu and Raspberry Pi OS**, including an x86 PC, without OpenWrt: the
distribution's own kernel, with the Morse driver built by DKMS. The same stack runs the CainTech
fleet on Ubuntu's kernel 7.0 (`7.0.0-38-generic`, x86) alongside Raspberry Pi nodes. If you know of earlier work,
please open an issue and we'll credit it. It stands on other people's work; see
[Credits](#credits-and-trademarks).

**This project is not affiliated with or endorsed by Gateworks, Morse Micro, Build With
Parallel, the Wi-Fi Alliance, or any other company named here.** It has not been through any
Wi-Fi Alliance certification programme, and nothing here is "Wi-Fi CERTIFIED".

- [What it runs on](#hardware)
- [Quick start](#quick-start)
- [Mesh parameters](#mesh-parameters)
- [How it works](#how-it-works)
- [Troubleshooting](docs/TROUBLESHOOTING.md)
- [Licence](#licence) / [Contributing](CONTRIBUTING.md)

## Hardware

| Part | Reference build | Notes |
|---|---|---|
| S1G radio | Gateworks **GW16167** M.2 E-key card (Morse Micro **MM8108**) | The build uses the driver's USB transport (`CONFIG_MORSE_USB=y`). For other MM8108 modules change `MORSE_BUILD_FLAGS` in `scripts/build-morse.sh`. |
| Raspberry Pi | **Raspberry Pi 5** with a PCIe-to-M.2 E-key HAT | Raspberry Pi OS or Ubuntu, 64-bit. `bootstrap.sh` enables PCIe and full USB current. |
| x86-64 | mini PC on **Ubuntu**, the S1G card in the internal M.2 E-key Wi-Fi slot | The slot must take a replaceable 2230 card (not CNVi-only, no Wi-Fi whitelist). |
| S1G antenna | 915 MHz antenna (US) | **Only antennas allowed by your module's certification.** |

Other MM8108 boards should work with the same stack, but only the hardware above has been run
by the author.

## Quick start

On each machine:

```bash
sudo apt install -y git                    # Raspberry Pi OS Lite has no git
git clone <this repository> && cd open-s1g-mesh
sudo ./install.sh                          # copies scripts to /opt/s1g-mesh, example config to /etc/s1g-mesh
sudo nano /etc/s1g-mesh/mesh.conf          # region, channel, mesh ID + password
sudo /opt/s1g-mesh/scripts/check-config.sh
sudo /opt/s1g-mesh/scripts/bootstrap.sh    # packages + builds Morse driver/firmware/supplicant (needs internet)
sudo reboot
sudo /opt/s1g-mesh/scripts/setup-node.sh   # starts the mesh at boot
sudo reboot
sudo /opt/s1g-mesh/scripts/mesh-status.sh
```

A healthy node lists its neighbours in `batctl n` within about 30 seconds.

Day to day: `sudo systemctl restart s1g-mesh` re-applies `mesh.conf`;
`sudo systemctl stop s1g-mesh` takes the node off the mesh.

### Morse Micro driver and supplicant

The radio needs Morse Micro's out-of-tree driver, firmware, `morse_cli` and their S1G fork of
`hostap` (`wpa_supplicant_s1g`). **None of that code or firmware is in this repository.**
`scripts/build-morse.sh` clones Morse Micro's public repositories at one pinned release and builds
them on your machine:

| Repository | Used for |
|---|---|
| `github.com/MorseMicro/morse_driver` | kernel driver (`morse`, `dot11ah`), built with DKMS |
| `github.com/MorseMicro/morse_cli` | `morse_cli` tool |
| `github.com/MorseMicro/morse-firmware` | firmware and board configuration files (BCFs) |
| `github.com/MorseMicro/hostap` | `wpa_supplicant_s1g`, built with `CONFIG_MESH=y` |

The pinned release is `mm8108-2.0.0` (override with `MORSE_VERSION=...`). **All four must be on
the same release.** Those projects keep their own licences, and the firmware has its own terms;
read them before you redistribute a built image.

## Mesh parameters

Everything lives in `/etc/s1g-mesh/mesh.conf` (see [config/mesh.conf.example](config/mesh.conf.example)).
These must be **identical on every node** of one mesh:

| Setting | Meaning |
|---|---|
| `COUNTRY` / `MORSE_COUNTRY` | where you operate. **Required, no default.** |
| `MESH_ID` | 802.11s mesh ID (broadcast) |
| `MESH_PASSWORD` | WPA3-SAE password, at least 12 characters. Management frames are protected (`ieee80211w=2`). |
| `CHANNEL`, `CHWIDTH_MHZ`, `OP_CLASS` | S1G channel, bandwidth (1/2/4/8 MHz) and operating class. **Required, no default.** For `COUNTRY="US"` the channel is checked against the US channel plan and `OP_CLASS` is filled in. Elsewhere you must set all three from your regulator's rules. |
| `BATMAN_ALGO` | `BATMAN_IV` (default) or `BATMAN_V` |
| `REGULATORY_CONFIRMED` | must be `yes`: you have checked the above is legal where you are |

Per node, optional: `BAT0_ADDRESS` (for example `10.250.0.11/24`) puts an address on `bat0`;
leave it empty to use `bat0` as a plain layer-2 link. `IF_S1G` names the radio if auto-detection
doesn't find it.

The reference US deployment used channel 44, 8 MHz, op_class 71 (centre 924 MHz). That is an
example of a valid US setting, not a recommendation for your site: narrower channels reach
further; wider ones are faster.

There is **no transmit-power setting**. The driver applies the limits for the country code and the
board configuration file.

## How it works

```
 [node A] ~~~ S1G 802.11s (encrypted radio links) ~~~ [node B] ~~~ [node C]
   bat0  <-------------- BATMAN-adv, one layer-2 network -------------->  bat0
```

- **Radio links vs. routes.** 802.11s only forms the encrypted radio links (`mesh_fwding=0`);
  BATMAN-adv chooses the multi-hop routes over `bat0`. Every node relays for the others.
- **Full-size frames.** The S1G interface's MTU is set to 1532 so `bat0` can carry 1500-byte
  frames without fragmenting.
- **Stable identity.** `bat0` gets a fixed, locally administered MAC derived from the S1G radio,
  so a node looks the same to your network after every reboot.
- **Leaves the rest alone.** No DHCP, no access points, no routes beyond `bat0`'s own subnet, and
  no firewall changes. NetworkManager is told to leave the S1G radio and `bat0` alone, and keeps
  everything else.

## Files

| Path | What |
|---|---|
| `install.sh` | copies everything to `/opt/s1g-mesh`, creates `/etc/s1g-mesh/mesh.conf` once |
| `scripts/check-config.sh` | validates the config without touching the radio |
| `scripts/bootstrap.sh` | packages, Pi boot options, driver country, then `build-morse.sh` |
| `scripts/build-morse.sh` | clones and builds the Morse stack at a pinned release |
| `scripts/setup-node.sh` | NetworkManager exclusion, systemd unit |
| `scripts/mesh-up.sh` / `mesh-down.sh` | the bring-up run by `s1g-mesh.service` |
| `scripts/mesh-status.sh` | health check |
| `tools/check.sh` | line-ending, syntax and secret checks before a release |

## Licence

Copyright (C) 2026 CainTech.

This program is free software; you can redistribute it and/or modify it under the terms of the
**GNU General Public License as published by the Free Software Foundation; either version 2 of the
License, or (at your option) any later version** (`GPL-2.0-or-later`). See [LICENSE](LICENSE).

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without
even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

GPL-2.0-or-later matches the Linux kernel world this lives in (the Morse driver and BATMAN-adv are
GPL-2.0 kernel code) while still letting the scripts be combined with GPL-3.0 projects.

## Credits and trademarks

- The 802.11s mesh supplicant configuration follows the examples published by **Gateworks** for
  the GW16167 and by **Morse Micro** for `wpa_supplicant_s1g`. The driver, firmware and supplicant
  are Morse Micro's, built from their public repositories.
- **Morse Micro** made this possible by publishing their MM8108 driver, `morse_cli`, firmware and
  S1G `hostap` fork openly on GitHub, and through the help on their community forum.
- **Build With Parallel / Data Slayer** (OpenMANET and
  [Haven](https://github.com/buildwithparallel/haven-manet-ip-mesh-radio)) showed 802.11s +
  BATMAN-adv over HaLow on the Raspberry Pi with OpenWrt. Their work proved the approach and
  inspired this stock-Linux version. Set `BATMAN_ALGO="BATMAN_V"` to match their nodes.
- **B.A.T.M.A.N. advanced** is developed by the open-mesh.org community.
- Wi-Fi® and Wi-Fi HaLow™ are trademarks of the Wi-Fi Alliance. Gateworks, Morse Micro, Raspberry
  Pi and Ubuntu are trademarks of their respective owners. They are used here only to describe
  compatible hardware and software; no affiliation or endorsement is implied.
