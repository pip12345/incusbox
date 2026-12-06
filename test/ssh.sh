#!/bin/bash
# Tests "ibx ssh" without incus: test/fake-incus/incus treats this machine as
# the box (exec runs locally as root, a proxy device is a root socat relay,
# like incus's forkproxy), and a local sshd on 127.0.0.1:2222 is the server.
#
# Run inside a disposable box as a user with passwordless sudo. Needs sshd
# (openssh-server) and socat. It writes and removes files in
# /etc/ssh/ssh_config.d, /usr/local/bin/ssh (the ibx wrapper), /run, and
# ~/.config/ibx + ~/.local/state/ibx (so don't run it where ibx is in real use).
set -uo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
IBX=$here/../ibx
T=$(mktemp -d)
export FAKE_INCUS_STATE=$T/state PATH=$here/fake-incus:$PATH XDG_RUNTIME_DIR=/tmp/ibxrt
pass=0 fail=0
check() { local n=$1; shift; if "$@"; then echo "PASS $n"; pass=$((pass+1)); else echo "FAIL $n"; fail=$((fail+1)); fi; }

# --- setup
rm -rf /tmp/ibxrt; mkdir -p /tmp/ibxrt; chmod 700 /tmp/ibxrt
ssh-keygen -q -t ed25519 -N '' -f "$T/key"
ssh-keygen -q -t ed25519 -N '' -f "$T/hostkey"
cp "$T/key.pub" "$T/authorized_keys"; chmod 600 "$T/authorized_keys" "$T/key"
sudo pkill -f "sshd.*$T" 2>/dev/null
sudo /usr/sbin/sshd -f /dev/null -o Port=2222 -o ListenAddress=127.0.0.1 -o "HostKey=$T/hostkey" \
	-o "AuthorizedKeysFile=$T/authorized_keys" -o "PidFile=$T/sshd.pid" -o PasswordAuthentication=no -o StrictModes=no -o UsePAM=yes
sudo tee /etc/ssh/ssh_config.d/90-ibxtest.conf >/dev/null <<EOF
Host ibxtest
	HostName 127.0.0.1
	Port 2222
	IdentityFile $T/key
	IdentitiesOnly yes
	StrictHostKeyChecking accept-new
	UserKnownHostsFile $T/known_hosts
EOF
mkdir -p ~/.config/ibx ~/.local/state/ibx
printf 'IBX_PROJECT=fake\nIBX_IMAGE=x\nIBX_PERSIST=()\nIBX_GPU=none\n' >~/.config/ibx/config
echo fake >~/.local/state/ibx/selected
id=$(printf ibxtest | sha256sum | cut -c1-12)
conf=/etc/ssh/ssh_config.d/05-ibx-$id.conf

start_share() {
	"$IBX" ssh ibxtest >"$T/ibx.log" 2>&1 &
	IBX_PID=$!
	for _ in $(seq 50); do grep -q Shared "$T/ibx.log" && return 0; sleep 0.2; done
	cat "$T/ibx.log"; return 1
}

echo "== share"
check "share starts" start_share
cat "$T/ibx.log"
check "box config written" test -f "$conf"
check "box socket owned by user" test -O "/run/ibx-ssh-$id.sock"
out=$(ssh ibxtest 'echo HELLO; whoami' 2>&1)
check "ssh through share works" grep -qx HELLO <<<"$out"
check "list shows destination" bash -c "'$IBX' list | grep -q ibxtest"

echo "== a running session ends when the share stops"
ssh ibxtest 'sleep 60' &
sess=$!
sleep 1
kill -TERM "$IBX_PID"; wait "$IBX_PID" 2>/dev/null
sleep 1
check "session ended with the share" bash -c "! kill -0 $sess 2>/dev/null"
check "box config removed" test ! -e "$conf"
check "box socket file removed" test ! -e "/run/ibx-ssh-$id.sock"
check "device removed" test ! -e "$T/state/dev/ssh-$id"
check "owner key removed" test ! -e "$T/state/keys/user.ibx.ssh-$id"
check "no master left" bash -c "! pgrep -f '[s]sh -M -S /tmp/ibxrt' >/dev/null"
tail -2 "$T/ibx.log"

echo "== fails closed when the socket is gone"
check "share starts again" start_share
"$here/fake-incus/incus" config device remove fake "ssh-$id"
check "ssh without socket fails" bash -c "! ssh -o ConnectTimeout=5 ibxtest true 2>/dev/null"
kill -TERM "$IBX_PID"; wait "$IBX_PID" 2>/dev/null

echo "== kill -9 leaves a share that the next command cleans up"
check "share starts again" start_share
kill -9 "$IBX_PID"; sleep 0.5
check "master survives kill -9" pgrep -f '[s]sh -M -S /tmp/ibxrt' >/dev/null
"$IBX" list >"$T/list.log" 2>&1
cat "$T/list.log"
check "stale share cleaned by list" test ! -e "$T/state/dev/ssh-$id"
check "stale box config removed" test ! -e "$conf"
sleep 0.5
check "orphaned master killed" bash -c "! pgrep -f '[s]sh -M -S /tmp/ibxrt' >/dev/null"

echo "== bad login fails cleanly"
out=$("$IBX" ssh nosuchhost.invalid 2>&1)
echo "$out" | tail -2
check "failed login reported" grep -q "login to nosuchhost.invalid failed" <<<"$out"
check "nothing left after failed login" bash -c "! ls '$T/state/dev' | grep -q ssh-"

# --- teardown
sudo kill "$(cat "$T/sshd.pid")"; sudo rm -f /etc/ssh/ssh_config.d/90-ibxtest.conf
rm -rf ~/.config/ibx ~/.local/state/ibx /tmp/ibxrt "$T"
echo "passed: $pass failed: $fail"
((fail == 0))
