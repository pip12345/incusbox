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
