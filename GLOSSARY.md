# Redmi AC2100 OpenWrt Build

A thin wrapper project that builds an OpenWrt firmware image for one router model, with Wi-Fi enabled on first boot.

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
The target, subtarget, and device selection identifying one router model: `ramips/mt7621` and `xiaomi_redmi-router-ac2100` here.
_Avoid_: target (alone, when the device matters)

**First-Boot Provisioning**:
The one-time configuration applied at the first boot of a fresh **Firmware Image**, before the user customises the device.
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
