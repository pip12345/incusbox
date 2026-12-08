#!/bin/bash
# Runs test/smoke.sh against real incus without touching your boxes. It uses a
# container (default ibx-smoke) with its own incus inside, and runs ibx and the
# smoke test in there. The container is created on first use and reused after
# that. Delete it with: incus delete -f ibx-smoke
#
# Run it wherever your incus client points at a project that allows nesting,
# for example inside a box with the lab project of docs/lab.md (which needs
# restricted.containers.nesting=allow).
#
# Inside the container:
#   - The bridge runs with ipv4.firewall=false. The default bridge rules
#     include "udp checksum set 0", which a container may not add.
#   - root gets subuids, so the inner incus can run unprivileged containers.
#   - /home is a tmpfs. ibx mounts with shift=true (idmapped mounts), and a
#     nested container may only create those on a filesystem it mounted
#     itself. The tmpfs is lost when the container restarts, which is fine:
#     the smoke test starts from a clean home anyway.
#   - incus client and server see the same paths, so test/incus runs with
#     IBX_TEST_HOST_PREFIX=/ (no translation).
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
dest=/root/$(basename "$repo")
ct=${IBX_NESTED_CT:-ibx-smoke}

if ! incus info "$ct" >/dev/null 2>&1; then
	echo "== creating $ct"
	incus launch images:fedora/45 "$ct" -c security.nesting=true -q
fi
[[ $(incus info "$ct" | awk '/^Status:/ {print $2}') == RUNNING ]] || incus start "$ct"

echo "== setting up incus in $ct"
# shellcheck disable=SC2016 # expands inside the container
incus exec "$ct" -- bash -c '
set -euo pipefail
for _ in $(seq 60); do getent hosts mirrors.fedoraproject.org >/dev/null && break; sleep 1; done
if ! command -v incus >/dev/null || ! command -v sshd >/dev/null || ! command -v socat >/dev/null; then
	dnf install -y -q incus openssh-server git-core procps-ng socat >/dev/null
fi
echo root:1000000:100000000 >/etc/subuid
echo root:1000000:100000000 >/etc/subgid
systemctl enable -q --now incus.socket incus
ln -sf /usr/bin/incus /usr/local/bin/incus
incus storage show default >/dev/null 2>&1 || incus storage create default dir
incus network show incusbr0 >/dev/null 2>&1 ||
	incus network create incusbr0 ipv4.address=10.77.0.1/24 ipv4.nat=true ipv6.address=none ipv4.firewall=false
incus profile device get default root pool >/dev/null 2>&1 ||
	incus profile device add default root disk path=/ pool=default >/dev/null
incus profile device get default eth0 network >/dev/null 2>&1 ||
	incus profile device add default eth0 nic network=incusbr0 name=eth0 >/dev/null
incus project show clanker >/dev/null 2>&1 ||
	incus project create clanker -c features.images=false -c features.profiles=false >/dev/null
mountpoint -q /home || mount -t tmpfs -o size=12g,mode=755 tmpfs /home
id tester >/dev/null 2>&1 || useradd -M tester
usermod -aG incus-admin tester
install -d -o tester -g tester /home/tester
rm -rf "$1"
' bash "$dest"

echo "== copying $repo into $ct"
incus file push -r -q "$repo" "$ct/root/"

echo "== running test/smoke.sh"
incus exec "$ct" -- env IBX_TEST_HOST_PREFIX=/ "$dest/test/smoke.sh"
