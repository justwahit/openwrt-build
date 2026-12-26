# OpenWrt build for Xiaomi Redmi Router AC2100

Builds the latest stable OpenWrt release (resolved at build time from
<https://github.com/openwrt/openwrt>; see ADR-0003) for the Redmi AC2100,
with **both 2.4 GHz and 5 GHz Wi-Fi enabled by default after flashing**,
so the router can be joined from a smartphone
immediately. Firmware is **IPv4-only by default** (no IPv6 services;
see ADR-0005) with packet steering enabled on all CPUs and no flow
offloading enabled by default (see ADR-0006). See `GLOSSARY.md` for
project terms, `docs/adr/0001-wifi-enabled-by-default.md` for why Wi-Fi
is provisioned this way, and
`docs/adr/0005-ipv4-only-default-and-offloading-defaults.md` for the
IPv4-only default.

## Device

| Item | Value |
|---|---|
| Device profile | `ramips/mt7621`, `xiaomi_redmi-router-ac2100` |
| SoC | MediaTek MT7621A (dual-core MIPS, 880 MHz) |
| RAM / flash | 128 MiB / 128 MiB NAND |
| 2.4 GHz radio | MT7603 (`kmod-mt7603`) |
| 5 GHz radio | MT7615 (`kmod-mt7615-firmware`) |

Distinct from the Mi Router AC2100 (`xiaomi_mi-router-ac2100`) — do not
mix up their images.

## Layout

```
configs/redmi-ac2100.config   Build Seed (.config seed for this device)
files/etc/uci-defaults/97-system   First-Boot Provisioning (hostname, timezone)
files/etc/uci-defaults/98-network  First-Boot Provisioning (steering, IPv4-only)
files/etc/uci-defaults/99-wifi     First-Boot Provisioning (enables Wi-Fi, country=US)
files/lib/upgrade/keep.d/openwrt-build  Preserves provisioning markers across sysupgrade
scripts/build.sh              resolve latest stable + feeds + seed/overlay + defconfig [--build]
openwrt/                      Build Tree (cloned by the script, git-ignored)
```

## Build

Prerequisites are the usual OpenWrt host tools (gcc/g++, make, git, perl,
python3, rsync, unzip, gawk, etc. — see
<https://openwrt.org/docs/guide-developer/toolchain/use-buildsystem>).

Verify only (resolves the latest stable tag — or switches an existing
build tree to it — installs feeds, copies seed + overlay, runs
`make defconfig`, checks the device is selected; no compile):

```sh
scripts/build.sh
```

Full compile (hours, many GB — downloads all sources first):

```sh
scripts/build.sh --build
```

Images land in:

```
openwrt/bin/targets/ramips/mt7621/
  openwrt-<resolved-version>-ramips-mt7621-xiaomi_redmi-router-ac2100-squashfs-sysupgrade.bin
  openwrt-<resolved-version>-ramips-mt7621-xiaomi_redmi-router-ac2100-squashfs-kernel1.bin
  openwrt-<resolved-version>-ramips-mt7621-xiaomi_redmi-router-ac2100-squashfs-rootfs0.bin
  openwrt-<resolved-version>-ramips-mt7621-xiaomi_redmi-router-ac2100-initramfs-kernel.bin
```

## GitHub Actions

`.github/workflows/build.yml` (see ADR-0002…0005 in `docs/adr/`):

- **Push to `main`** — verify only: resolves the latest stable tree, installs
  feeds, expands the seed and checks the device selection, LuCI, and the
  (default IPv4-only) package variant (minutes, no compile).
- **Daily schedule (04:17 UTC)** — checks whether the latest stable OpenWrt
  already has a published release tagged `openwrt-<version>`. If yes, does
  nothing (beyond history cleanup/heartbeat below). If no, builds it and
  publishes it as described under Manual dispatch — **the release job stages
  and validates a draft first, then deletes every existing public release
  (and its tag) and promotes the draft, so only the newest firmware remains
  published**.
- **Manual dispatch** (*Actions → Build → Run workflow*) — full compile.
  Leave **openwrt_ref** empty for the latest stable release, or set it
  (e.g. `v25.12.7`) to pin that run to an exact version:
  downloads/ccache are cached between runs, a failed parallel build retries
  once serially (`make -j1 V=s`), and the four `.bin` images plus
  `sha256sums`/`config.buildinfo` are uploaded as an artifact
  (`redmi-ac2100-firmware-<YYYYMMDD>-<short-sha>-<ipv4|ipv6>`,
  7-day retention). Manual Release publication refuses to replace an
  existing Release for the same OpenWrt tag with the opposite variant.
  Leave **enable_ipv6** unchecked (default) for an IPv4-only image — see
  ADR-0005; that is also what the daily schedule builds. Tick it only to
  keep the upstream IPv6 services for that run. Tick **release** to also
  publish them as the (single, newest) GitHub Release tagged
  `openwrt-<version>` — after deleting all older releases; the release
  body records which variant was built.

At the start of manual and scheduled runs, completed runs of this workflow
other than the current one are deleted, so the Actions tab shows only the
current run (old artifacts/logs go with them; published Releases are
unaffected). GitHub auto-disables schedules after 60 days without
repository activity; a heartbeat commit at most every ~50 days keeps this
one alive on a best-effort basis — if it ever stops, re-enable with
`gh workflow enable build.yml`.

Dependabot opens weekly PRs to update the workflow's actions.

## First-boot defaults

On the first boot of a fresh image, `97-system` sets:

- Hostname: `RedmiAC2100` for `xiaomi,redmi-router-ac2100` (derived from
  `board_name` without its vendor prefix for any other non-generic
  board added later, sanitised to `[A-Za-z0-9-]` and capped at 63
  chars).
- Timezone: `Asia/Jakarta` (`WIB-7`).

`97-system` is guarded by a one-time marker (`/etc/.openwrt-build/system-provisioned`,
kept across sysupgrade by `files/lib/upgrade/keep.d/openwrt-build`), so
subsequent upgrades never overwrite system settings — even if you reset
hostname back to `OpenWrt` or timezone back to `UTC`/`GMT0`. When
upgrading from older firmware without the marker yet, fallback guards
leave a customised hostname intact (only replaces empty/`OpenWrt`), and
only change timezone when both `zonename` and `timezone` are still empty
or upstream default (`UTC`/`GMT0`).

`99-wifi` enables both radios with:

- SSID: `OpenWrt` (same on 2.4 GHz and 5 GHz)
- Security: WPA2-PSK (`psk2`), key `change-me-1234`
- Country: `US` on both radios (channels/htmode/txpower left on
  auto/default — note that `US` limits 2.4 GHz to channels 1–11 and
  enables UNII-1/UNII-3 on 5 GHz; verify this complies with your local
  spectrum regulations, e.g. Indonesia when using `Asia/Jakarta`)

> **Change the key on first login.** `change-me-1234` is documented here,
> so anyone who reads this repo knows it until you change it. A one-time
> marker (`/etc/.openwrt-build/wifi-provisioned`, kept across sysupgrade
> by `files/lib/upgrade/keep.d/openwrt-build`) ensures upgrades never
> touch Wi-Fi again — even if you keep SSID `OpenWrt` and only change
> the key, encryption, country, or disabled state. When upgrading from
> older firmware without the marker yet, a fallback guard skips any
> interface that no longer matches fresh upstream defaults.

`98-network` additionally applies:

- On first boot / factory reset only (guarded by
  `/etc/.openwrt-build/network-provisioned`, with a fallback guard for
  older firmware without a marker):
  - Packet steering: **Enabled (all CPUs)** (`packet_steering=2`;
    promotes empty or the upstream MT7621 default `1` set by
    `01_enable_packet_steering`, while leaving an explicit `0` intact
    on markerless upgrades).
  - Hardware flow offloading is enabled by default on fresh installs
    and factory resets (`flow_offloading=1` and
    `flow_offloading_hw=1`; ADR-0006). Markerless upgrades with both
    options unset receive the same default; explicit `0` or `1`
    choices are preserved. Once marked, LuCI changes survive sysupgrade.
- On IPv4-only images (always run, including after sysupgrade): removes
  the IPv6 settings generated at first boot or preserved from an
  IPv6-enabled image (ULA prefix, `ip6assign`, DHCPv6 WAN interface,
  RA/DHCPv6 options, the DHCP DUID, the `odhcpd` section, static IPv6
  routes/addresses, the default IPv6 firewall rules and the `wan6`
  zone membership, the uhttpd IPv6 listeners; forces `ndp=disabled`),
  since the IPv6 service packages are not shipped (kernel IPv6
  remains; ADR-0005). IPv6 forwarding is also forced off
  (`net.ipv6.conf.{all,default}.forwarding=0` in `/etc/sysctl.conf`)
  and PPPoE interfaces get `ipv6=0`. AAAA
  replies are also filtered in dnsmasq (`filter_aaaa=1`), so clients
  using the router as resolver get IPv4 only (DoH/alternate resolvers
  bypass this).
- On IPv6-enabled images when transitioning from IPv4-only (tracked in
  `/etc/.openwrt-build/ip-variant`, or no marker yet with
  `filter_aaaa=1`): restores `filter_aaaa=0`, deletes `ndp=disabled`,
  recreates the default IPv6 firewall rules and the `wan6` zone
  membership, re-adds the uhttpd IPv6 listeners, drops the IPv6
  forwarding lines from `/etc/sysctl.conf` again and deletes the
  forced PPPoE/6rd opt-outs (the DHCP DUID and `odhcpd` section
  regenerate via upstream uci-defaults) to match upstream OpenWrt
  defaults so IPv6 works properly. Subsequent IPv6-enabled upgrades leave user-customised `filter_aaaa`/`ndp`
  untouched.

To change the defaults before building, edit
`files/etc/uci-defaults/97-system`, `files/etc/uci-defaults/98-network`,
and `files/etc/uci-defaults/99-wifi`.

## Flashing

> **There is no single `factory.bin` for this device.** Installing over
> stock Xiaomi firmware needs the split Factory Images (`kernel1.bin` +
> `rootfs0.bin`) written to their respective NAND partitions; the stock
> web UI will not accept OpenWrt images. Follow the install methods on
> <https://openwrt.org/toh/xiaomi/xiaomi_redmi_router_ac2100> for your
> starting point (stock web-exploit over HTTP, or Breed bootloader with
> `autoboot.command "boot flash 0x600000"`), and **back up the factory
> partitions first** — the wrong partition or boot slot can bootloop or
> brick the device.

- **Already running OpenWrt:** upgrade with the `sysupgrade.bin` image
  (LuCI *System → Upgrade* or `sysupgrade`), via Breed, or the initramfs
  image for recovery.
- **Stock Xiaomi firmware:** use the `kernel1.bin`/`rootfs0.bin` pair per
  the TOH instructions above.
- **Breed bootloader:** flash `sysupgrade.bin` from Breed's web console
  once Breed's autoboot points at the OpenWrt kernel partition.

Recovery paths if something goes wrong: Breed web recovery, stock TFTP
recovery, and UART serial (115200 8N1, 3.3 V).

## Customising

- More packages: add `CONFIG_PACKAGE_<name>=y` lines to
  `configs/redmi-ac2100.config`, then re-run `scripts/build.sh --build`.
- IPv6: builds are IPv4-only by default (ADR-0005). To keep the upstream
  IPv6 services instead, build with `OPENWRT_WITH_IPV6=1 scripts/build.sh --build`
  (CI equivalent: tick **enable_ipv6** on manual dispatch).
- OpenWrt version: by default the latest stable release is resolved
  automatically (ADR-0003). To build an exact version instead — for
  rollback or reproducibility — set the env var, e.g.
  `OPENWRT_REF=v25.12.7 scripts/build.sh --build` (this also skips the
  online resolution, so it works offline with an existing tree). If the
  resolved ref differs from an existing build tree, the script switches
  it automatically (`make clean`, preserving `dl/`); tracked
  modifications in the tree abort the switch — commit/stash them or
  delete `openwrt/` first.
