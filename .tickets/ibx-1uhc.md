---
id: ibx-1uhc
status: open
deps: [ibx-fmco]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 2
assignee: pip
---
# Migrate the current agent container into ibx

One-off script, not an ibx feature. Copy persisted dirs from the old container's /root into the shared state dir, rewrite /root paths to the user's home where state is keyed by path (~/.claude.json projects, ~/.claude/projects/-root, opencode db, pi sessions). Do after ibx works and while the old session is not running. Then move the ibx repo to the host and mount it.

