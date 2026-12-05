---
id: ibx-sxka
status: closed
deps: [ibx-ypmb]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 2
assignee: pip
parent: ibx-fmco
---
# ibx list / stop / rm

list: boxes, state, IPv4, mounts, ssh share active.
stop NAME: incus stop.
rm NAME: incus delete --force. Shared state is never deleted by rm (it belongs to all boxes).


## Notes

**2026-12-05T22:12:50Z**

Implemented and verified by test/smoke.sh. rm and nuke ask for confirmation unless -y.
