#!/bin/bash
# End-to-end smoke test of ibx against real incus, run from inside a container
# whose incus client is trusted by the host (see test/incus for the path
# translation this needs).
#
# Run as root in the dev container. It acts as an unprivileged test user,
# creates a box, exercises every command, and deletes the box at the end.
# test/nested.sh sets up such a container with its own incus and runs this.
#
# Needs sshd (openssh-server): the ssh share test logs in to a local sshd on
# 127.0.0.1:2222. Needs socat: a socat listener stands in for the Wayland
# compositor.
#
# Env:
#   IBX_TEST_USER         test user (default tester), must have incus client config
#   IBX_TEST_PROJECT      incus project to use (default clanker)
#   IBX_TEST_HOST_PREFIX  this container's rootfs path on the host
#   IBX_TEST_BOX          box name (default ibxt)
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
user=${IBX_TEST_USER:-tester}
project=${IBX_TEST_PROJECT:-clanker}
prefix=${IBX_TEST_HOST_PREFIX:-/var/lib/incus/storage-pools/default/containers/clanker_fedora45/rootfs}
box=${IBX_TEST_BOX:-ibxt}
home=$(getent passwd "$user" | cut -d: -f6)
uid=$(id -u "$user")

pass=0
fail=0
ok() { printf 'PASS %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf 'FAIL %s\n' "$1"; fail=$((fail + 1)); }
check() { # check NAME CMD... : pass if CMD succeeds
	local name=$1
	shift
	if "$@"; then ok "$name"; else bad "$name"; fi
}

# Run a shell snippet as the test user with ibx and the wrapper on PATH.
as_user() {
	su - "$user" -c "export PATH=$home/ibx-test-bin:\$PATH IBX_TEST_HOST_PREFIX=$prefix WAYLAND_DISPLAY=$wl_sock; $1"
}

# Stand-in for the host's Wayland socket: every connection gets WAYLAND_OK.
wl_sock=$home/ibx-test-wayland.sock
wl_pid=$home/ibx-test-wayland.pid

echo "== setup"
# Leftovers from an aborted run would make create and the ssh test fail.
incus --project "$project" delete -f "$box" "${box}gpu" >/dev/null 2>&1 || true
sshd_dir=/run/ibx-smoke-sshd
if [[ -f $sshd_dir/pid ]]; then kill "$(cat "$sshd_dir/pid")" 2>/dev/null || true; fi
rm -rf "$sshd_dir" /etc/ssh/ssh_config.d/90-ibxtest.conf
if [[ -f $wl_pid ]]; then kill "$(cat "$wl_pid")" 2>/dev/null || true; fi
rm -f "$wl_sock" "$wl_pid"
socat UNIX-LISTEN:"$wl_sock",fork SYSTEM:'echo WAYLAND_OK' &
echo $! >"$wl_pid"
rm -rf "$home/ibx-test-bin" "$home/.config/ibx" "$home/.local/share/ibx" "$home/code" "$home/elsewhere" "$home/moveme" "$home/moved"
chown "$user:" "$home"
install -d -o "$user" "$home/ibx-test-bin"
install -o "$user" -m 0755 "$here/../ibx" "$here/incus" "$home/ibx-test-bin/"

echo "== init"
# Pre-write the default config pointed at the test project: init would
# otherwise try to create project "ibx", which a restricted cert cannot.
install -d -o "$user" "$home/.config" "$home/.config/ibx"
# shellcheck source=/dev/null
(source <(sed -n '/^default_config() {$/,/^}$/p' "$here/../ibx") && default_config) |
	sed -e "s/^IBX_PROJECT=.*/IBX_PROJECT=$project/" -e 's/^IBX_GPU=.*/IBX_GPU=none/' -e 's/^IBX_WAYLAND=.*/IBX_WAYLAND=yes/' >"$home/.config/ibx/config"
chown "$user" "$home/.config/ibx/config"
as_user "ibx init"
check "init kept config" grep -q "^IBX_PROJECT=$project$" "$home/.config/ibx/config"
check "init wrote setup.sh" test -x "$home/.config/ibx/setup.sh"
check "state dir is private" test "$(stat -c %a "$home/.local/share/ibx/state")" = 700

echo "== gpu preflight"
sed -i 's/^IBX_GPU=.*/IBX_GPU=nvidia/' "$home/.config/ibx/config"
if out=$(as_user "ibx create ${box}gpu" 2>&1); then bad "create without toolkit fails"; else ok "create without toolkit fails"; fi
check "toolkit error mentions nvidia-container-toolkit" grep -q nvidia-container-toolkit <<<"$out"
check "no box left behind by gpu preflight" bash -c "! incus --project $project info ${box}gpu >/dev/null 2>&1"
sed -i 's/^IBX_GPU=.*/IBX_GPU=none/' "$home/.config/ibx/config"

echo "== wayland preflight"
if out=$(as_user "WAYLAND_DISPLAY= ibx create ${box}wl" 2>&1); then bad "create without wayland socket fails"; else ok "create without wayland socket fails"; fi
check "wayland error mentions IBX_WAYLAND=no" grep -q IBX_WAYLAND=no <<<"$out"
check "no box left behind by wayland preflight" bash -c "! incus --project $project info ${box}wl >/dev/null 2>&1"

echo "== create"
as_user "ibx create $box"
as_user "mkdir -p ~/code/foo ~/elsewhere"

echo "== select"
rm -f "$home/.local/state/ibx/selected"
if out=$(as_user "cd ~/code/foo && ibx exec -- true" 2>&1); then bad "no selection refused"; else ok "no selection refused"; fi
check "no-selection error hints ibx set" grep -q "ibx set NAME" <<<"$out"
if as_user "ibx set nosuchbox" >/dev/null 2>&1; then bad "set unknown box refused"; else ok "set unknown box refused"; fi
as_user "ibx set $box"
check "set shows selection" test "$(as_user "ibx set")" = "$box"
# Mount via the selection. No PATH mounts $PWD.
as_user "cd ~/code/foo && ibx mount"

echo "== overlapping mounts"
as_user "mkdir -p ~/code/foo/sub ~/.claude"
refused_overlap() { # refused_overlap NAME PATH
	local out
	if out=$(as_user "ibx mount $2" 2>&1); then bad "$1"; else check "$1" grep -q overlaps <<<"$out"; fi
}
refused_overlap "mount inside a mount refused" "$home/code/foo/sub"
refused_overlap "mount around a mount refused" "$home/code"
refused_overlap "mount over a persisted dir refused" "$home/.claude"

echo "== exec in mounted dir"
out=$(as_user "cd ~/code/foo && ibx exec -- bash -c 'id -u; pwd; echo \$CLAUDE_CONFIG_DIR; touch made-in-box; echo state1 > ~/.claude/marker; sudo -n true && echo SUDO_OK; stat -c %u ~ ~/.config ~/.local/share ~/code; git --version'" 2>&1)
echo "$out"
check "runs as test uid" grep -qx "$uid" <<<"$out"
check "cwd is mounted dir" grep -qx "$home/code/foo" <<<"$out"
check "CLAUDE_CONFIG_DIR set" grep -qx "$home/.claude" <<<"$out"
check "passwordless sudo" grep -qx SUDO_OK <<<"$out"
check "home and mount parents owned by user" test "$(grep -cx "$uid" <<<"$out")" -ge 5
check "setup.sh installed git" grep -q '^git version' <<<"$out"
check "file made in box is owned by user on host" test "$(stat -c %u "$home/code/foo/made-in-box")" = "$uid"
check "persisted file landed in state dir" test "$(cat "$home/.local/share/ibx/state/.claude/marker")" = state1

if as_user "cd ~/code/foo && ibx exec bash" >/dev/null 2>&1; then bad "exec requires --"; else ok "exec requires --"; fi

echo "== wayland"
# The client keeps its side open (sleep) because the incus proxy closes the
# whole connection when one side ends its input, before the reply arrives.
wl_cmd="cd ~/code/foo && ibx exec -- bash -c 'echo \$WAYLAND_DISPLAY; sleep 3 | socat - UNIX-CONNECT:\$WAYLAND_DISPLAY'"
out=$(as_user "$wl_cmd" 2>&1)
echo "$out"
check "WAYLAND_DISPLAY points at the shared socket" grep -qx /run/ibx-wayland.sock <<<"$out"
check "box reaches the host wayland socket" grep -qx WAYLAND_OK <<<"$out"
# The socket is created while the box boots, so check it is still usable
# after a restart.
as_user "ibx stop"
out=$(as_user "$wl_cmd" 2>&1)
check "wayland socket works after restart" grep -qx WAYLAND_OK <<<"$out"

echo "== agents installed"
agents_cmd="cd ~/code/foo && ibx exec -- bash -c 'opencode --version && echo OPENCODE_OK; pi --version && echo PI_OK; test ~/.local/bin/pig -ef ~/.pig/bin/pig && pig version && ~/.pig/toolchains/go/bin/go version && echo PIG_OK; claude --version && echo CLAUDE_OK; ls ~/.local/share/claude/versions | wc -l; ls ~/.pi/agent/install/releases | wc -l'"
out=$(as_user "$agents_cmd" 2>&1)
echo "$out"
for a in OPENCODE PI PIG CLAUDE; do check "$a runs after create" grep -qx "${a}_OK" <<<"$out"; done
installs_before=$(tail -n 2 <<<"$out")
pig_path="$home/.local/share/ibx/state/.pig/bin/pig"
pig_before=$(stat -c '%i %y' "$pig_path")
check "launchers dir is not persisted" test ! -e "$home/.local/share/ibx/state/.local/bin"

echo "== exec outside mounts"
if out=$(as_user "cd ~/elsewhere && ibx exec -- true" 2>&1); then bad "exec outside mounts refused"; else ok "exec outside mounts refused"; fi
check "refusal hints ibx mount" grep -q "ibx mount $home/elsewhere" <<<"$out"

echo "== shell falls back to home"
out=$(as_user "cd ~/elsewhere && ibx shell </dev/null; cd ~/elsewhere && echo pwd | ibx shell" 2>&1)
check "shell outside mounts lands in home" grep -qx "$home" <<<"$out"

echo "== list"
out=$(as_user "ibx list" 2>&1)
echo "$out"
check "list marks selected box" grep -q "^\* $box " <<<"$out"
check "list shows mount" grep -q "mounts *~/code/foo$" <<<"$out"

echo "== forward"
as_user "ibx forward 18080"
check "forward device added" bash -c "incus --project $project config device show $box | grep -q '^f-18080:'"
out=$(as_user "ibx list" 2>&1)
check "list shows forward" grep -q "forwards *18080$" <<<"$out"
if as_user "ibx forward 18080" >/dev/null 2>&1; then bad "forward twice refused"; else ok "forward twice refused"; fi

echo "== ssh share"
# A local sshd on 127.0.0.1:2222 stands in for a remote host. ibx ssh logs in
# to it from here and shares that login with the box.
install -d -m 755 "$sshd_dir" # sshd reads authorized_keys as the test user
ssh-keygen -q -t ed25519 -N '' -f "$sshd_dir/hostkey"
as_user "rm -f ~/ibx-test-key ~/ibx-test-key.pub && ssh-keygen -q -t ed25519 -N '' -f ~/ibx-test-key"
cp "$home/ibx-test-key.pub" "$sshd_dir/authorized_keys"
/usr/sbin/sshd -f /dev/null -o Port=2222 -o ListenAddress=127.0.0.1 -o "HostKey=$sshd_dir/hostkey" \
	-o "AuthorizedKeysFile=$sshd_dir/authorized_keys" -o "PidFile=$sshd_dir/pid" \
	-o PasswordAuthentication=no -o StrictModes=no -o UsePAM=yes
cat >/etc/ssh/ssh_config.d/90-ibxtest.conf <<EOF
Host ibxtest
	HostName 127.0.0.1
	Port 2222
	IdentityFile $home/ibx-test-key
	IdentitiesOnly yes
	StrictHostKeyChecking no
	UserKnownHostsFile /dev/null
	LogLevel ERROR
EOF
ssh_id=$(printf ibxtest | sha256sum | cut -c1-12)
as_user "ibx ssh ibxtest >~/ssh-share.log 2>&1 & echo \$! >~/ssh-share.pid"
for _ in $(seq 50); do grep -q Shared "$home/ssh-share.log" && break; sleep 0.2; done
check "ssh share starts" grep -q Shared "$home/ssh-share.log"
out=$(as_user "cd ~/code/foo && ibx exec -- ssh ibxtest 'echo HELLO'" 2>&1)
check "ssh from the box goes through the share" grep -qx HELLO <<<"$out"
out=$(as_user "ibx list" 2>&1)
check "list shows ssh share" grep -q "ssh *ibxtest$" <<<"$out"
kill -TERM "$(cat "$home/ssh-share.pid")"
for _ in $(seq 50); do grep -q "SSH sharing with" "$home/ssh-share.log" && break; sleep 0.2; done
check "share stops on TERM" grep -q "SSH sharing with" "$home/ssh-share.log"
check "no ssh device left" bash -c "! incus --project $project config device show $box | grep -q '^ssh-'"
check "no ssh owner key left" test -z "$(incus --project "$project" config get "$box" "user.ibx.ssh-$ssh_id")"
check "box ssh config removed" incus --project "$project" exec "$box" -- test ! -e "/etc/ssh/ssh_config.d/05-ibx-$ssh_id.conf"
kill "$(cat "$sshd_dir/pid")"
rm -rf "$sshd_dir" /etc/ssh/ssh_config.d/90-ibxtest.conf

echo "== nuke"
as_user "ibx nuke -y"
out=$(as_user "cd ~/code/foo && ibx exec -- bash -c 'cat ~/.claude/marker; ls made-in-box; id -un'" 2>&1)
echo "$out"
check "persisted state survives nuke" grep -qx state1 <<<"$out"
check "mount survives nuke" grep -qx made-in-box <<<"$out"
check "user recreated after nuke" grep -qx "$user" <<<"$out"
check "forward survives nuke" bash -c "incus --project $project config device show $box | grep -q '^f-18080:'"
out=$(as_user "$wl_cmd" 2>&1)
check "wayland socket works after nuke" grep -qx WAYLAND_OK <<<"$out"
out=$(as_user "$agents_cmd" 2>&1)
echo "$out"
check "nuke kept PiG binary" test "$(stat -c '%i %y' "$pig_path")" = "$pig_before"
for a in OPENCODE PI PIG CLAUDE; do check "$a runs after nuke" grep -qx "${a}_OK" <<<"$out"; done
check "nuke relinked agents without reinstalling" test "$(tail -n 2 <<<"$out")" = "$installs_before"

echo "== unmount"
as_user "ibx unmount ~/code/foo"
check "unmount removes the leftover mountpoint" incus --project "$project" exec "$box" -- test ! -e "$home/code/foo"
as_user "ibx unforward 18080"
out=$(as_user "ibx list" 2>&1)
check "mount gone from list" bash -c "! grep -q 'mounts' <<<'$out'"
check "forward gone from list" bash -c "! grep -q 'forwards' <<<'$out'"

echo "== mount moved away on host"
as_user "mkdir -p ~/moveme && ibx mount ~/moveme && ibx stop && mv ~/moveme ~/moved"
out=$(as_user "ibx list" 2>&1)
check "list marks missing mount" grep -q " ~/moveme  (missing on host)$" <<<"$out"
if out=$(as_user "ibx shell </dev/null" 2>&1); then bad "start with missing mount refused"; else check "start with missing mount refused" grep -q "ibx unmount PATH" <<<"$out"; fi
as_user "ibx unmount ~/moveme"
check "box starts after unmounting the missing mount" as_user "ibx shell </dev/null >/dev/null"
check "unmount of a stopped box removes the leftover mountpoint" incus --project "$project" exec "$box" -- test ! -e "$home/moveme"

echo "== persisted dir deleted on host"
as_user "ibx stop && rm -rf ~/.local/share/ibx/state/.ssh"
check "box starts with a deleted persisted dir" as_user "ibx shell </dev/null >/dev/null"
check "deleted persisted dir is recreated" test -d "$home/.local/share/ibx/state/.ssh"

echo "== rm"
as_user "ibx rm -y"
check "box deleted" bash -c "! incus --project $project info $box >/dev/null 2>&1"
if as_user "ibx set" >/dev/null 2>&1; then bad "rm clears selection"; else ok "rm clears selection"; fi
check "state kept after rm" test -f "$home/.local/share/ibx/state/.claude/marker"

kill "$(cat "$wl_pid")" 2>/dev/null || true
rm -f "$wl_sock" "$wl_pid"

echo
echo "passed: $pass failed: $fail"
((fail == 0))
