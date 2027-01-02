# OpenWrt Firmware Build

This context produces installable OpenWrt firmware for a specific router, with
first-boot configuration and a preselected web interface.

## Language

**Device profile**:
OpenWrt's named hardware definition that determines the target-specific
firmware outputs for a router.

**Firmware image**:
An OpenWrt output built for a **Device profile** and used to install or upgrade
the router's firmware.

**Stable release**:
An official, versioned OpenWrt or Vantage release that is not marked as a
prerelease.

**LAN gateway address**:
The IP address assigned to the router's local network interface and used by
devices on that network to reach the router.

**Vantage package set**:
The Vantage LuCI theme and dashboard included in the firmware.
