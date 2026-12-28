# Integration layers

Applied to the pinned stock GKI tree by `scripts/forge.py prepare`:

1. Wire the pinned KernelSU-Next source through `drivers/kernelsu`.
2. Copy the pinned SUSFS sources and apply its `50_add_susfs` patch between the
   checked Python vendor-header prepare/restore transformations in `scripts/layers.py`.
3. Apply the vendored ZeroMount VFS driver patch after the compatibility helper.
   The unused Wild_KSU-specific `70_ksu_safety` patch is not carried.
4. Run the pinned vpnhide `builtin/scripts/integrate.py apply` command through
   uv. It exports and verifies a complete patch before applying its output. This vendors
   shared/generated headers, adds the in-tree driver and applies its call-site
   patches. No loadable vpnhide object is required.
5. Apply `patches/local/series` in its declared order, with zero fuzz.
6. Regenerate the defconfig from `configs/husky.fragment`.

The app-profile root permission comes from upstream KernelSU-Next and is checked
by the recipe. There is no second copy under `patches/ksu`.

The ZeroMount patch comes from Super-Builders; its actual bytes are versioned
here. The userspace checkout is pinned separately to `okhsunrog/zeromount` in
`versions.env`; syncing that repository does not update the kernel driver.
`patches/local/10_zeromount-readdir.patch` fixes the driver's directory traversal:
native filesystem cookies are kept separate from virtual entry state, and
injected entries use the normal directory actor after native EOF. It uses the
existing Android KABI reserve slots in `struct file` to preserve its layout.
SUSFS and vpnhide integration inputs are pinned by repository commit.
Fuzzy patching is retained for these upstream patch formats, with failures
propagated rather than suppressed. Review offsets/context during upgrades.
The output is retained in `build/patch-report.json`, including failed steps.

`CONFIG_MODULE_SIG_PROTECT` is disabled so Google-signed stock modules are not
rejected for exporting protected symbols. `CONFIG_MODVERSIONS` remains enabled;
matching a cosmetic `uname` suffix is not a replacement for KMI/symbol-CRC
compatibility. The release gate checks the final configuration.

## IPv4 rerouting by socket UID

The local patch initializes `flowi4_uid` with `sock_net_uid(net, sk)`
in `ip_route_me_harder()` before the new lookup. This matches the IPv6
path. Without it a second lookup can use UID 0 for traffic from a
non-root socket. With no full socket, the helper supplies UID 0 in the
network namespace's user namespace.

Run `sh tests/ipv4-reroute-uid.sh` as root in a disposable guest booted
with the target Image. It uses a new network namespace and needs iproute2,
iptables-legacy, unshare, setpriv and iputils ping. These GKI builds have
IP_NF_MANGLE but no NF_TABLES. An OUTPUT mark change exercises the same
IPv4 rerouting function as a route-type nftables chain.

Dummy links never reply. Read POSTROUTING packet counts in order
`app0/root0`. Expect 1/0 for UID 1000, 2/0 after marking a second UID 1000
packet, then 2/1 after a marked UID 0 control. A regression sends the
second packet through root0 and produces 1/1.
