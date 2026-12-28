# Pixel 8 Pro validation

## November 2026 host build

Google's `CP4A.261105.040.A1` factory `boot.img` contains Linux
`6.1.172-android14-11-g8d0115b07367-ab16385437`. The custom Image uses that
kernel/common revision, the same Clang `r487747c` and `LTO_NONE`. Kleaf's strict
KMI checks passed. An offline comparison of `Module.symvers` and stock module
exports resolved all versioned imports from 59 `system_dlkm` modules, 62
4 KiB `vendor_dlkm` modules and 210 `vendor_kernel_boot` ramdisk modules with
matching CRCs. The five alternate 16 KiB vendor modules were excluded.

The build reports KernelSU Next code `33405`, SUSFS `v2.3.0` and UAPI 6.
The official CI Manager APK for `33405` passed Android signature verification
with a certificate in the kernel's trust list. The ZeroMount patch applied
with fuzz and offsets. Device boot and functional validation are pending.

## Python workflow release, 2026-09-15

Installed release `20260915T001956Z-fe8ce79b2439` in slot `_a`, including the
signed manager APK. The release was built with the Python orchestration and
vpnhide integrator pinned to merged commit `64530f6555a9d997f80db8b55341e461955bd0c2`.
Backup: `dist/backup-20260915T011758Z` (private; do not publish).

After reboot, the full boot partition and repacked image both had SHA-256
`a26f11b1054e4e943b0f1803bb485495496475fb3f47450e4744609d086b61e1`.
Android completed boot, root worked, the manager package was installed, and
`ksud profile get '$'` returned JSON through the direct root ioctl.

SUSFS intentionally changed `uname -r` to its configured spoofed value.
`/proc/version` retained the expected `-ge4470993d947-ab15260412` suffix.
The verification command now reads that banner instead of `uname`, and rejects
companion status belonging to an earlier boot. The banner check is not an
Image identity check; the boot hash above provides separate flash evidence.

The companion status matched the current boot ID and reported `runtime=builtin`,
`loaded=1`. Its installed activator, post-fs-data and service scripts matched
the release ZIP byte-for-byte, so no companion reinstall was needed.
The control node reported backend `0x4`, error `0x0`, and nonzero per-UID counters.
ZeroMount reported scenario `Full`, an active engine and one active VFS rule
redirecting `/product/etc/CarrierSettings/others.pb` to the imsforge replacement.

WiFi connected and Android reported validated internet access. WiFi and Bluetooth
kernel modules were loaded. The available dmesg contained no panic, Oops,
unknown-symbol or module-version mismatch messages. Bluetooth pairing, calling,
audio, suspend and a new controlled VPN hiding probe were not exercised during
this installation. Earlier tests below are separate evidence, not repeated tests
of this release.

## Previous release, 2026-09-14

Release: `20260914T191818Z-fe8ce79b2439`, KSU fork
`fe8ce79b24392530d197a26280a0dafadbad1e0f`, boot slot `_a`.

The repacked boot Image matched the release Image. Flash readback matched the
repacked boot image. Android booted with root available. The kernel logged the
configured manager certificate match (1288 bytes) and crowned the stable
manager package. Its UI reported `Working`, `BUILT-IN (GKI2)`, kernel and manager
`33276-4`, Hybrid hooks and SUSFS `v2.3.0 (GKI)`.

The installed `ksud` reads app profiles as JSON directly as root. A default
non-root profile read/set-same/read round trip passed without UID impersonation.

The user removed NoMount and vpnhide_kmod in the manager; their directories
disappeared after reboot. The canonical vpnhide configuration SHA-256 stayed
unchanged across removal. The built-in companion installed successfully.

ZeroMount `v2.0.216-dev` detected scenario `Full`, driver `v1`, and SUSFS `v2.3.0`.
Its release ZIP SHA-256 matched the GitHub release asset digest recorded in
BUILDING.md. Installation completed after physical volume-down confirmation.
After reboot, `sys.boot_completed=1`, the manager still reported `Working`, and
its metamodule status reported `Installed` without the old NoMount label.
ZeroMount reported `engine_active: Some(true)` and `engine: active rules: 2`.
The imsforge module used `strategy=Vfs rules=2/2`. The visible
`/product/etc/CarrierSettings/others.pb` SHA-256 matched its module replacement.
This checks file delivery, not carrier registration or IMS calling.

The vpnhide companion reported `runtime=builtin`, `loaded=1`, and
`detail=in-tree backend live`; the control node reported `backend 0x4` and
`error 0x0`. No vpnhide loadable module was present. The native probe created a
temporary, unrouted TUN interface. Root and an unconfigured control UID could
query its hardware address; the configured target UID received `ENODEV` and
did not enumerate it. Android also omitted the unaddressed interface from the
control UID's enumeration, so that observation alone is not attributed to
vpnhide. The probe removed the interface automatically. This is a UID-scoped
native test, not a complete VPN application or leak test.

The installed CLI repeated the profile round trip successfully on the final
boot. WiFi and Bluetooth kernel modules loaded; the captured dmesg contained no
kernel panic, Oops, unknown-symbol or module-version mismatch errors. Radio
connectivity, audio and suspend were not exhaustively exercised.

Host validation: three recipe regression tests, shellcheck, Python compilation,
and Git whitespace checks passed. The native vpnhide probe compiled for Android
arm64 with `-Wall -Wextra -Werror`.

The original pre-migration boot image remains locally at
`dist/backup-20260914T190950Z/boot-before.img`, SHA-256
`19705286447a1e61d5ecd2f536754d6256b5dddc37284029108286a1a9a996e2`.
Backups contain private module/configuration state and must not be published.

## IPv4 UID regression · ARM64 QEMU · 2026-12-28

Booted the previous and patched kernel Images in separate guests without
external networking. The [route test](../tests/ipv4-reroute-uid.sh) failed
on the previous Image with cumulative app0/root0 counts of 1/1 after the
OUTPUT mark. The patched Image produced 2/0, then 2/1 with the UID 0 control.
The built-in VPNHide driver registered as backend 0x4. No runtime policy was
loaded. This test did not involve a physical phone.

The patched 6.1.172 build ID was `d11b4474d9baf4050f5a7a20da41817dd9cb4e0b`.
Module.symvers was byte-identical to the previous B2 build.

## Pixel 8 Pro · hardware validation · 2026-12-28

The previous kernel reproduced the IPv4 failure on Android 17
`CP4A.261205.008.B2`. The patched image passed a trial boot and two boots
from the active partition. The running GNU build ID matched the tested build
above. BootControl marked the slot successful.

- Partition checked by readback — `boot_a`
- SHA-256 — `09c9e90d22c5587f1a29693bb47ec444bfe2dffa8630b8d006d3e6f289d765f4`
- IPv4 — 5/5 runs in isolated network namespaces. The Android adaptation used
  system iptables in legacy mode and BusyBox setuidgid. Packet counters progressed
  from 1/0 to 2/0 to 2/1, including the UID 0 control.
- VPN Hide Core `317ed7be` — Auto selected Builtin (0x4). Eight fresh
  self-tests with filesystem checks enabled passed 22/22 each.
- SELinux remained enforcing. The routing test used dummy interfaces only.
  These checks do not establish long-term stability or external VPN behavior.
