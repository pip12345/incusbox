---
id: ibx-fmco
status: open
deps: []
links: []
created: 2026-12-05T22:05:52Z
type: epic
priority: 0
assignee: pip
---
# ibx v1: disposable incus boxes for coding agents

One bash script (ibx) run on the host. Manages incus containers (boxes) for coding agents.

Goals:
- Nuke a box's OS at will without losing agent state (auth, sessions, harness installs).
- Inside every box the agent runs as the host user (same name, uid, gid, home path) with passwordless sudo. Never root.
- Easily share host folders into a box.
- Share host SSH agent temporarily.
- NVIDIA GPU in every box.

Non-goals for v1: menu/TUI, per-box configs, self-access toggle, lab project, migration tooling inside ibx.

