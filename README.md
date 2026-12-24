# OpenWrt build for Xiaomi Redmi Router AC2100

Builds OpenWrt (pinned `v25.12.7` from <https://github.com/openwrt/openwrt>)
for the Redmi AC2100, with **both 2.4 GHz and 5 GHz Wi-Fi enabled by
default after flashing**, so the router can be joined from a smartphone
immediately. See `GLOSSARY.md` for project terms and
`docs/adr/0001-wifi-enabled-by-default.md` for why Wi-Fi is provisioned
this way.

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
files/etc/uci-defaults/99-wifi  First-Boot Provisioning (enables Wi-Fi)
scripts/build.sh              clone/pin + feeds + seed/overlay + defconfig [--build]
openwrt/                      Build Tree (cloned by the script, git-ignored)
```

## Build

Prerequisites are the usual OpenWrt host tools (gcc/g++, make, git, perl,
python3, rsync, unzip, gawk, etc. — see
<https://openwrt.org/docs/guide-developer/toolchain/use-buildsystem>).

Verify only (clones the pinned tag, installs feeds, copies seed + overlay,
runs `make defconfig`, checks the device is selected; no compile):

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
  openwrt-25.12.7-ramips-mt7621-xiaomi_redmi-router-ac2100-squashfs-sysupgrade.bin
  openwrt-25.12.7-ramips-mt7621-xiaomi_redmi-router-ac2100-squashfs-kernel1.bin
  openwrt-25.12.7-ramips-mt7621-xiaomi_redmi-router-ac2100-squashfs-rootfs0.bin
  openwrt-25.12.7-ramips-mt7621-xiaomi_redmi-router-ac2100-initramfs-kernel.bin
```

## GitHub Actions

`.github/workflows/build.yml` (see `docs/adr/0002-ci-full-builds-manual-releases-opt-in.md`):

- **Push to `main`** — verify only: clones the pinned tree, installs feeds,
  expands the seed and checks the device selection (minutes, no compile).
- **Manual dispatch** (*Actions → Build → Run workflow*) — full compile:
  downloads/ccache are cached between runs, a failed parallel build retries
  once serially (`make -j1 V=s`), and the four `.bin` images plus
  `sha256sums`/`config.buildinfo` are uploaded as an artifact
  (`redmi-ac2100-firmware-<YYYYMMDD>-<short-sha>`, 7-day retention).
  Tick **release** to also publish them as a permanent GitHub Release
  tagged `build-<YYYYMMDD>-<short-sha>`.

Dependabot opens weekly PRs to update the workflow's actions.

## First-boot Wi-Fi defaults

On the first boot of a fresh image, `99-wifi` enables both radios with:

- SSID: `OpenWrt` (same on 2.4 GHz and 5 GHz)
- Security: WPA2-PSK (`psk2`), key `change-me-1234`
- Country and channels: left on auto/default (set your own in LuCI)

> **Change the key on first login.** `change-me-1234` is documented here,
> so anyone who reads this repo knows it until you change it. The script
> is guarded: it skips any interface whose SSID you have already changed,
> so reboots/upgrades will not overwrite your customised settings.

To change the defaults before building, edit `files/etc/uci-defaults/99-wifi`.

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
- Different OpenWrt version: change `OPENWRT_REF` in `scripts/build.sh`
  (delete `openwrt/` first so it re-clones at the new ref).
