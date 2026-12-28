#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Isolated Android GKI equivalent of the nft route-output UID regression test.
set -eu
exec unshare -n sh -eu <<'TEST'
ip link set lo up
for d in app0 root0; do
    ip link add "$d" type dummy
    ip link set "$d" up
done
ip addr add 192.0.2.1/32 dev app0
ip route add 198.51.100.1/32 dev app0 src 192.0.2.1
ip route add 198.51.100.1/32 dev root0 table 100
ip rule add pref 100 uidrange 0-0 lookup 100
echo '0 65535' > /proc/sys/net/ipv4/ping_group_range
rules() { iptables-legacy -t mangle "$@"; }
for d in app0 root0; do
    rules -A POSTROUTING -d 198.51.100.1 -o "$d" -j ACCEPT
done
probe() {
    setpriv --reuid="$1" --regid="$1" --clear-groups \
        ping -4 -n -c 1 -W 1 198.51.100.1 >/dev/null || [ "$?" = 1 ]
    rules -nvxL POSTROUTING
}
echo 'Unmarked'
before=$(probe 1000)
echo "$before"
echo "$before" | grep -q '^ *1 .* app0 ' || exit 2
echo "$before" | grep -q '^ *0 .* root0 ' || exit 2
rules -A OUTPUT -d 198.51.100.1 -j MARK --set-mark 1
echo 'Marked'
after=$(probe 1000)
echo "$after"
rules -nvxL OUTPUT | grep '^ *1 .* MARK ' || exit 2
if echo "$after" | grep -q '^ *1 .* root0 '; then
    echo 'FAIL: marked UID 1000 packet used the UID 0 route'
    exit 1
fi
echo "$after" | grep -q '^ *2 .* app0 ' || exit 2
echo "$after" | grep -q '^ *0 .* root0 ' || exit 2
# Check the UID 0 route is still effective and not just unused for all traffic.
echo 'Marked UID 0 control'
control=$(probe 0)
echo "$control"
rules -nvxL OUTPUT | grep '^ *2 .* MARK ' || exit 2
echo "$control" | grep -q '^ *2 .* app0 ' || exit 2
echo "$control" | grep -q '^ *1 .* root0 ' || exit 2
echo 'PASS: both UID 1000 packets used app0, UID 0 used root0'
TEST
