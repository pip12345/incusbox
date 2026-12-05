---
id: ibx-67rf
status: open
deps: []
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 3
assignee: pip
---
# Fence the agent's incus access

The agent's incus cert (persisted in ~/.config/incus) is trusted for a project with restricted.devices.disk=allow and no path list, so it can mount any host path (including /) into its own container. Set restricted.devices.disk.paths or move the cert to a separate lab project. Not blocking ibx.

