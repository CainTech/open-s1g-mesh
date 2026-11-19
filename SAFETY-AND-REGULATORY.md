# Safety and regulatory information

**Read this before you power on a radio built with this project.** It is general information to
help you ask the right questions. **It is not legal advice and it is not a compliance
certificate.** Rules change and differ by country; check the current rules with your regulator,
and get professional advice where this document says so.

**The operator is responsible for compliance.** Whoever installs and runs a node is responsible for
it being legal where it is used: the frequency band, channel, bandwidth, transmit power, antenna,
duty cycle, labelling and any licence the country requires. This project and its authors are not.

## 1. Region and frequency

IEEE 802.11ah uses sub-GHz spectrum, and **every region allocates it differently**. Some
countries have no allocation that S1G can use at all; in those, do not operate it.

| Region (examples only - verify) | Band | What to know |
|---|---|---|
| United States | 902-928 MHz | Unlicensed under **FCC Part 15** (digital-modulation devices typically under 47 CFR 15.247). You must not cause harmful interference and must accept interference (15.5): the band is shared with other users, including licensed ones. |
| Canada | 902-928 MHz | ISED rules (RSS-247 / RSS-Gen), similar to the US but separately certified. |
| EU / UK | 863-868 MHz (and parts of 915-921 MHz in some countries) | Short Range Device rules (ERC Rec 70-03, ETSI EN 300 220): low power (often 25 mW ERP), duty-cycle or listen-before-talk limits, narrow channels. US-style 4/8 MHz channels are not possible. |
| Japan | around 916-928 MHz | ARIB STD-T108 rules and Japanese type approval. |
| Australia / New Zealand | 915-928 MHz | class licence (LIPD) conditions. |
| Others (e.g. Korea, Singapore, India, China) | various | different bands, bandwidths and limits. |

How the project enforces this:

- **There is no default region and no default channel.** `COUNTRY`, `CHANNEL` and `CHWIDTH_MHZ`
  are empty in the example config, and every script that touches a radio refuses to start until
  they are set and `REGULATORY_CONFIRMED="yes"`.
- For `COUNTRY="US"` the channel must be a valid US S1G channel for the chosen bandwidth.
  **Outside the US the project has no channel table**: you must supply the channel and operating
  class yourself, from your rules.
- The country code is passed to the Morse driver (`country=`) and to the S1G supplicant, so the
  radio applies its regulatory tables.
- **There is no transmit-power setting**, and you should not raise power by any other means
  (`iw ... set txpower`, `morse_cli`, modified BCF files, or driver changes).

## 2. Certified modules, antennas and amplifiers

- **Use only radio modules certified for your country** (for example an FCC ID in the US, a CE/UKCA
  Declaration of Conformity in Europe), and use them **only as their certification allows**.
  A module certified for one region is not automatically legal in another.
- Modular certification usually comes with **conditions**: the specific antenna types and maximum
  gains tested, cable and connector types, labelling of the host ("Contains FCC ID: ..."), and
  sometimes professional installation. Read the module's grant and integration guide.
- **Antennas change the legal limit.** Use only antennas of the type and gain listed for the
  module. A higher-gain antenna can push radiated power over the limit even at the same
  transmit setting.
- **Do not add amplifiers.** An external RF amplifier will generally void the certification and
  exceed the limits.
- The board configuration file (BCF) loaded with the firmware carries the module's calibration
  and power settings. Use the BCF your module vendor specifies for its certification.
- Changes or modifications not approved by the party responsible for compliance can void your
  authority to operate the equipment.
- A finished product you sell or rent (rather than build for yourself) can need its own testing,
  labelling and authorisation even when it uses a certified module.

### Checking a module's certification (example: Gateworks GW16167)

You normally do **not** certify the module yourself: the module maker does, and you use it within
their grant. To check:

1. **Find the FCC ID** on the module's label, in its datasheet, or from the vendor. Gateworks lists
   the GW16167 as FCC certified; get the exact FCC ID and the integration guide from Gateworks.
2. **Look it up** in the FCC Equipment Authorization database (fcc.gov, "FCC ID Search"). The
   grant and its exhibits show the approval type (full or limited modular), the frequency range,
   the antennas tested and their maximum gain, the RF exposure distance, and the labelling rule.
3. **Ask the vendor which firmware and BCF the grant covers**, and use exactly that BCF. The
   BCF sets calibration and power per board, so a BCF for a different board can put you outside
   the grant.
4. **Match your antenna** to the type and gain in the grant (and the cable/connector, if listed).
5. **Label the host** as the grant requires (for example "Contains FCC ID: ...").
6. **For anything you sell or rent**, the finished device also needs the host's own compliance
   (for example the unintentional-radiator rules for the computer), and possibly more if you go
   outside the module's conditions. A test lab or a Telecommunication Certification Body (TCB)
   can tell you exactly what is needed.

## 3. RF exposure

Keep people at least the **separation distance stated in the module's certification** (for
mobile devices this is commonly 20 cm, but use the figure for your module and antenna) from every
antenna while it transmits. Mount antennas where people do not routinely stand or sit next to them,
and do not co-locate several transmitters closer than their certifications allow.

## 4. Outdoor and weather use

- Use enclosures with a suitable ingress rating, cable glands and drip loops; allow for heat
  (sun on a closed box) and condensation.
- Masts and outdoor antennas need secure mounting, and grounding / lightning protection to your
  local electrical code. Keep clear of power lines.
- Secure cables so they are not trip hazards, especially around people and animals.

## 5. Not for critical use

This software is provided **as is, without warranty of any kind** (see sections 11 and 12 of the
[GNU GPL](LICENSE)). It is **not designed, tested or certified for life-safety, medical, emergency
communications, or critical-infrastructure use**, or any use where a failure could cause injury,
death, or serious damage. Do not use it for those.

## 6. Security

- **Choose a strong mesh password.** The scripts refuse empty, short and sample passwords, but only
  you can make it strong and unique.
- The mesh uses **WPA3-SAE with protected management frames** (`key_mgmt=SAE`, `ieee80211w=2`).
  Do not weaken it. Anyone with the mesh password is on the same layer-2 network as every node, so
  treat it like a network key.
- `/etc/s1g-mesh/mesh.conf` holds the mesh password; keep it root-only (`chmod 600`, which the
  installer sets). Anyone with physical access to a node's storage can read it: protect the
  hardware and change the mesh password if a node is lost.
- Use **SSH keys** and disable SSH password logins. This project does not create users or enable
  password logins.
- **Keep the hosts updated** (`apt upgrade`), and rebuild the Morse stack when you move to a new
  pinned release. This project doesn't touch the firewall: `bat0` is a network interface like any
  other, so filter it with your own firewall as you would a wired port.

## 7. Export and encryption

This repository is publicly available source code. It configures, but does not itself implement,
encryption (the WPA3-SAE and CCMP code is in Morse Micro's `hostap` and the Linux kernel). Some
countries regulate the export of software that uses encryption; in the US, publicly available
encryption source code is generally treated differently from commercial products, and a
notification may be needed in some cases. **Confirm the export and encryption-notification
position for your situation before publishing or shipping hardware** - for example with an export
compliance professional. This note is not legal advice.

## 8. Things to have a professional check

Before relying on this for a product or service, have a qualified person review:

1. **RF compliance** of your exact hardware: module certification and its conditions, antennas,
   cables, host labelling, and whether your finished device (especially one you sell or rent)
   needs its own testing or authorisation. A test lab or RF compliance consultant.
2. **Channel and power settings** for every country you operate in, especially outside the US.
3. **Electrical and outdoor installation**: mains supplies, RCD/GFCI, grounding and lightning
   protection for masts.
4. **Export and encryption** classification and any notification.
5. **Licensing and trademarks**: the GPL choice and contributor terms (see CONTRIBUTING.md), and use
   of third-party names (the project avoids "Wi-Fi HaLow" in its name because it is a Wi-Fi
   Alliance trademark).
6. **Liability and insurance** if you deploy it for customers or the public.
