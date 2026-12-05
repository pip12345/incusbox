---
id: ibx-2ngs
status: closed
deps: []
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# Test ibx from inside the clanker container

ibx is meant to run on the host, but development happens inside a container that talks to host incus over TLS (restricted project clanker). Disk device sources are host paths, so tests run ibx through a wrapper that rewrites local paths to their host location (container rootfs under /var/lib/incus/storage-pools/...).
Cannot test from here: project creation (cert is restricted to clanker), real host ownership with shift.


## Notes

**2026-12-05T22:12:50Z**

test/smoke.sh + test/incus (path-translating wrapper). Run as root in the dev container: ./test/smoke.sh. Last run: 27 passed, 0 failed.
