# Hardware flow offloading enabled by default

**First-Boot Provisioning** (`98-network`) enables hardware flow offloading on a fresh **Firmware Image** or factory reset by setting `flow_offloading=1` and `flow_offloading_hw=1` in the firewall defaults section. This applies to both the IPv4-only and IPv6-enabled variants and reverses the no-offloading default in the earlier revision of this decision while leaving the IPv4-only default and packet steering promotion to all CPUs (`packet_steering=2`) unchanged.

## Considered Options

- Acting on installs that already have the `network-provisioned` marker: rejected. The marker means **First-Boot Provisioning** already ran; user changes to flow offloading in LuCI must survive later sysupgrades.
- Replacing explicit `flow_offloading=0` or `flow_offloading_hw=0`: rejected. A markerless upgrade preserves either explicit disablement, while a hardware default is applied only when both options are unset.
- Overwriting an existing software or hardware choice on a markerless upgrade: rejected. If either option is non-empty, **First-Boot Provisioning** leaves both unchanged rather than guessing that a preserved `=1` came from this project or from the user.
- Using software flow offloading instead of hardware: rejected for this default. The Redmi AC2100 MT7621 has MTK PPE/HNAT support, and hardware offloading is the selected default. Software offloading remains available in LuCI for manual opt-in only if needed.
- Excluding `kmod-nf-flow`/`kmod-nft-offload` from the image: rejected. They are firewall4 dependencies, so they remain available for manual configuration.
- Applying hardware offloading independently of the MT7621 Device Profile: rejected. The project currently builds only the Redmi AC2100, and hardware mode is intended for that supported PPE/HNAT device. The settings remain standard firewall4 UCI values and can be changed manually on variants.

## Consequences

- On fresh installs and factory resets, firewall defaults enable hardware flow offloading (`flow_offloading=1` and `flow_offloading_hw=1`), alongside packet steering on all CPUs. The `network-provisioned` marker records the provisioning run.
- On upgrades from markerless firmware, the hardware default is applied only when both flow-offloading options are unset. Existing explicit `0` or `1` values are preserved, and software or hardware choices are not migrated.
- Once marked, provisioning never rewrites flow-offloading values, so LuCI changes and sysupgrade preservation remain effective.
- Hardware offloading is not fully compatible with every QoS/SQM setup. Users can disable hardware or flow offloading manually in LuCI or restore the software path if their use case requires it.
- ADR-0005 remains in force for the IPv4-only variant and packet steering, with its offloading claims amended to point here.
