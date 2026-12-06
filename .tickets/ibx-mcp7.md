---
id: ibx-mcp7
status: in_progress
deps: [ibx-ypmb]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# ibx ssh: foreground SSH agent sharing

ibx ssh NAME: add a proxy device linking host $SSH_AUTH_SOCK into the box (socket owned by the user, mode 0600), print 'Ctrl-C to stop', wait. On Ctrl-C / terminal close (INT/TERM/HUP) remove the device.
SSH_AUTH_SOCK inside the box points at the fixed socket path.
Hard kills (kill -9, crash) leave the device behind: every ibx command removes leftover ssh devices whose owner process is gone. Ibx list shows boxes with an active share.
The agent can use the keys but cannot copy them. Existing SSH connections survive revocation until closed.


## Notes

**2026-12-05T22:12:50Z**

Implemented. NOT verified end to end: project clanker forbids proxy devices. Verified: when the device add fails, the owner key is cleaned up. Unverified: forkproxy (host root) connecting to the host agent (OpenSSH ssh-agent allows root peers, gcr-ssh-agent unknown), stale-share cleanup after kill -9.

**2026-12-06T01:36:24Z**

Redesigned like devbox: ibx ssh [USER@]HOST. ssh -M logs in on the host (host keys, ~/.ssh/config, prompts). The control socket reaches the box through proxy device ssh-<id> at /run/ibx-ssh-<id>.sock, and /etc/ssh/ssh_config.d/05-ibx-<id>.conf in the box routes "ssh HOST" through it (ControlMaster no, ProxyCommand false so it fails closed). Agent sharing is removed.
Finding: normal ssh multiplexing passes the client's file descriptors over the control socket. The proxy device relays bytes only, so sessions fail with "failed to receive fd 0 from client". Mounting the real socket instead would need box uid == host uid (raw.idmap + host /etc/subuid change), which is not wanted. Fix: the mux proxy mode (ssh -O proxy) works through a relay. ibx installs /usr/local/bin/ssh in the box, which asks ssh -G for the ControlPath and adds -O proxy only for ibx share sockets.
kill -9 of ibx ssh leaves the ssh master running (it is a child). The owner key stores the master's proc token too, and stale cleanup kills it.
Verified by test/ssh.sh (fake incus + local sshd, 19/19): share, ssh through it, list, running session ends when the share stops, cleanup, fails closed without the socket, kill -9 cleanup incl. orphaned master, failed login. Not verified with real incus or an interactive TTY.
Also fixed: has_device used "incus ... | grep -q", which with pipefail can report no match when grep exits early.
