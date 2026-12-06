---
id: ibx-67rf
status: closed
deps: []
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 3
assignee: pip
---
# Fence the agent's incus access

The agent's incus cert (persisted in ~/.config/incus) is trusted for a project with restricted.devices.disk=allow and no path list, so it can mount any host path (including /) into its own container. Set restricted.devices.disk.paths or move the cert to a separate lab project. Not blocking ibx.

## Notes

**2026-12-06T18:49:47Z**

Won't fix. Boxes are trusted devboxes: sharing ~/.config/incus through IBX_PERSIST and having full access to the unrestricted ibx project is intended. An agent that should be fenced gets its own restricted incus project and a cert tied to that project. The containers it manages there are not ibx boxes, so ibx needs no change for this. The old clanker project is gone and its fedora45 cert has been removed from trust.

