# Redmi AC2100 OpenWrt Build

A thin wrapper project that builds OpenWrt firmware images (currently targeting the Redmi AC2100), with Wi-Fi enabled on first boot.

## Language

**Build Seed**:
The minimal committed device selection from which the full build configuration is generated for a single device.
_Avoid_: .config, config file

**Build Tree**:
A cloned OpenWrt source tree produced by the build script, inside which the **Firmware Image** is compiled.
_Avoid_: vendor tree, openwrt repo

**Firmware Image**:
The installable OpenWrt artifact built for the **Device Profile**, carrying the **Build Seed** configuration and any file overlay.
_Avoid_: factory image, sysupgrade (unless the **Sysupgrade Image** is meant)

**Device Profile**:
The target, subtarget, and device selection identifying a router model (currently `ramips/mt7621` and `xiaomi_redmi-router-ac2100`).
_Avoid_: target (alone, when the device matters)

**First-Boot Provisioning**:
The default configuration applied on the first boot of a fresh **Firmware Image** (or after a factory reset). Because OpenWrt re-executes provisioning scripts on the first boot after a **Sysupgrade Image** upgrade as well, user-customisable defaults are guarded so preserved settings stay intact across upgrades, while variant-enforcing IPv4-only cleanup always runs.
_Avoid_: default config, setup script

**Sysupgrade Image**:
A **Firmware Image** for upgrading a device already running OpenWrt.
_Avoid_: upgrade file

**Factory Images**:
The split pair of images (`kernel1.bin` and `rootfs0.bin`) for installing OpenWrt over stock Xiaomi firmware; there is no single-image equivalent for this device.
_Avoid_: factory.bin

**CI Workflow**:
The automated pipeline definition that produces a **Firmware Image** without a local machine, with a fast verification path on push, a full path on demand, and a scheduled path that builds only when a newer **Latest Stable Release** exists.
_Avoid_: GitHub Actions (the generic feature), workflow

**Build Run**:
One execution of the full **CI Workflow** path that compiles a **Firmware Image**.
_Avoid_: build, run (alone)

**Firmware Release**:
The published download of the newest **Firmware Image** from a **Build Run**, tagged by its OpenWrt version; publishing a newer one deletes all older releases, so only the latest remains.
_Avoid_: artifact, release build, release history

**Latest Stable Release**:
The newest stable upstream OpenWrt tag in existence when a build runs, resolved at build time rather than recorded in this repository.
_Avoid_: pinned ref, branch HEAD, snapshot, latest (alone)

**IPv4-only Firmware Image**:
The default **Firmware Image** variant, with no IPv6-specific service, feature or configuration active: the upstream IPv6 service packages are excluded at build time, config-generated IPv6 settings and the default IPv6 firewall rules are removed by **First-Boot Provisioning** (and restored when an image preserving that config is upgraded to an **IPv6-enabled Build Run**), while the kernel IPv6 stack and the built-in IPv6 capability of essential dual-stack components remain in the image.
_Avoid_: non-IPv6 build, IPv6-disabled firmware

**IPv6-enabled Build Run**:
A **Build Run** that keeps the upstream IPv6 default packages, selected per-build (workflow input or local env) against the IPv4-only default.
_Avoid_: IPv6 build (alone)
