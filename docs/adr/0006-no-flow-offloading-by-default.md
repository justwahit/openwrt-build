# No flow offloading enabled by default

**First-Boot Provisioning** (`98-network`) no longer sets firewall flow offloading: a fresh **Firmware Image** (or factory reset) keeps the upstream OpenWrt default, with `flow_offloading` and `flow_offloading_hw` unset — the state LuCI writes for its "no offloading" choice — because software flow offloading proved unstable in real use on the Redmi AC2100 (MT7621). This reverses only the offloading part of ADR-0005; the IPv4-only default and the packet steering promotion to all CPUs (`packet_steering=2`) are unchanged.

## Considered Options

- Actively migrating existing installs (deleting a preserved `flow_offloading=1` once on upgrade, or on every provisioning run): rejected. **First-Boot Provisioning** guards user-customisable defaults so preserved settings survive sysupgrade, and a preserved `=1` cannot be distinguished from a value the user deliberately set in LuCI after the old default was applied. Only fresh installs become offloading-free by default.
- Explicitly writing `flow_offloading=0`: rejected. Unset is upstream's canonical "off" (LuCI deletes the option, and consumers treat unset as `0`), and provisioning writing the option at all would still be regulating flow offloading — the function being removed.
- Excluding `kmod-nf-flow`/`kmod-nft-offload` from the image: rejected. They are not seed selections; `firewall4` depends on `kmod-nft-offload` (which pulls `kmod-nf-flow`) from upstream default packages, so they ship regardless. Leaving them keeps manual enablement in LuCI possible, at the user's own risk.
- Hardware flow offloading: still rejected, as in ADR-0005. Provisioning now touches neither `flow_offloading` nor `flow_offloading_hw`.

## Consequences

- On fresh installs and factory resets, neither software nor hardware flow offloading is ever enabled by this project; packet steering (all CPUs) remains the only promotion in the marker-guarded block of `98-network`, and the `network-provisioned` marker is unchanged.
- Devices already running a firmware that enabled `flow_offloading=1` keep it across a sysupgrade with preserved configuration. The upgrade alone does not fix them: flow offloading must be disabled manually in LuCI (Firewall → General Settings), or removed with a factory reset.
- ADR-0005 remains in force for the IPv4-only variant and packet steering, with its offloading claims amended to point here.
