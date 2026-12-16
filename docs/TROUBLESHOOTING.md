# Troubleshooting

Start with `sudo /opt/s1g-mesh/scripts/mesh-status.sh` on the node that misbehaves. These are the
problems met while running this mesh in the field, and what fixed them.

## No mesh peers at all

**Symptom:** `iw dev <s1g-iface> station dump` is empty, `batctl n` shows nobody, and
`/var/log/wpa_supplicant_s1g.log` contains `Failed to execute morse_cli ... Mesh Config`.

**Cause:** the supplicant was built from a different release line than the driver. Morse Micro's
`hostap` repository's default branch was the old 1.x line; a 1.x supplicant sets up the mesh
through `morse_cli` commands (`mesh_config`, `mbca`, `dynamic_peering`) that the 2.x `morse_cli`
no longer has, so the radio never gets its mesh ID.

**Fix:** every Morse repository (driver, `morse_cli`, firmware, `hostap`) on the **same** tag.
`build-morse.sh` forces all four onto `MORSE_VERSION`, even an older checkout already on disk,
and refuses to finish if the supplicant is still a 1.x build. `mesh-status.sh` shows all versions.

## Peers on some nodes but not others

Every node must have the same `MESH_ID`, `MESH_PASSWORD`, `CHANNEL`, `CHWIDTH_MHZ`, `OP_CLASS`,
`S1G_PRIM_CHWIDTH`, `MORSE_COUNTRY` and `BATMAN_ALGO`. One different value and that node stays
alone. Compare `mesh.conf` across nodes (`sha256sum` of the mesh section helps). Also check
`MESH_RSSI_THRESHOLD`: a weak link below it is never formed.

## Radio links but no BATMAN-adv neighbours

The 802.11s peers show in `iw dev <s1g-iface> station dump` but `batctl n` is empty: the nodes
probably run different routing algorithms. `batctl ra` shows this node's; every node needs the same
`BATMAN_ALGO` (OpenMANET nodes use `BATMAN_V`).

## The S1G interface never appears

`mesh-up.sh` waits 60 s for it. If it is still missing: `lsmod | grep morse`, `dmesg | grep -i morse`,
`lsusb`. On a Pi, check `dtparam=pciex1` and `usb_max_current_enable=1` in the boot config and that
the M.2 carrier is seated. Firmware and BCF files belong in `/lib/firmware/morse/`.

## After a kernel update

DKMS rebuilds the Morse driver for each newly installed kernel, and Ubuntu boots the newest kernel
by default, so the next reboot runs a kernel the mesh may never have run on. Before rebooting a
node you depend on:

- `dkms status` lists `morse` as `installed` for the new kernel. If the build failed, it isn't
  listed (see `/var/lib/dkms/morse/*/build/make.log`).
- `modinfo batman-adv` works for the new kernel. Some Ubuntu kernels ship it only in
  `linux-modules-extra-<version>`; `bootstrap.sh` installs that for the running kernel only.

If the radio doesn't come up after the reboot, pick the previous kernel once from the GRUB menu
(**Advanced options for Ubuntu**; hold Shift or tap Esc at start-up) and report the kernel version.

| Kernel | Result |
|---|---|
| Ubuntu `7.0.0-38-generic` (x86) | mesh runs (weeks of uptime with Pi nodes) |
| Raspberry Pi OS `6.18.34+rpt-rpi-2712` (Pi 5) | the Morse driver fails to build with DKMS |

Reports for other kernels are welcome (open an issue with `uname -r` and the result).

## Interface doesn't enter mesh-point mode

See `/var/log/wpa_supplicant_s1g.log`. The supplicant must be built with `CONFIG_MESH=y`
(`build-morse.sh` does this). The order matters: the mesh comes up first, then `bat0` is created
on top of it.

## bat0 looks like a new device after every reboot

`bat0` gets a new random MAC each time it is created, so DHCP servers and switches saw a new
device on every reboot. **Fix (built in):** `bat0` gets a fixed, locally administered MAC derived
from the S1G radio's MAC. `mesh-status.sh` shows it.

## NetworkManager fights over the radio

`setup-node.sh` writes `/etc/NetworkManager/conf.d/10-s1g-mesh-unmanaged.conf` with the S1G
interface's name and `bat0`. If the interface was renamed later, run `setup-node.sh` again. Use
`interface-name:` entries there; `mac:` wildcards are not valid.

## Slow throughput

If the driver refuses MTU 1532 on the S1G interface, BATMAN-adv fragments 1500-byte frames (works,
slightly slower). Narrower channels trade speed for range. `iw dev <s1g-iface> station dump` shows
the per-peer bitrate and signal.

## "this kernel's batman-adv has no BATMAN_V"

Ubuntu's kernels (seen on 7.0.0-38 and 7.0.0-44, x86-64) build `batman-adv` with
`# CONFIG_BATMAN_ADV_BATMAN_V is not set`, so only BATMAN_IV is available; Raspberry Pi OS kernels have both.
Check with `batctl ra` (it lists the algorithms the module offers) or
`grep BATMAN_ADV_BATMAN_V /boot/config-$(uname -r)`.

Every node in a mesh must run the same algorithm. Either keep `BATMAN_ALGO="BATMAN_IV"` everywhere, or build
batman-adv from the upstream release (https://www.open-mesh.org) with `CONFIG_BATMAN_ADV_BATMAN_V=y`, ideally
through DKMS so it is rebuilt for each new kernel, on every node that lacks it.
