---
id: ibx-hwoj
status: closed
deps: [ibx-p39k]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# Config and ibx init

Config: ~/.config/ibx/config, sourced bash. Global, applies to all boxes.
- IBX_PROJECT (default ibx)
- IBX_IMAGE (default images:fedora/45, NOT the cloud variant: cloud-init can create a default user that collides with our uid)
- IBX_PERSIST: array of dirs under $HOME that survive nuke
- IBX_CMD: default command for ibx open (opencode)
- IBX_GPU: nvidia | none
Setup script: ~/.config/ibx/setup.sh, runs as root in the box on create and nuke, IBX_USER set. Installs packages.

ibx init (once on the host):
- check incus is reachable
- create the incus project (reusing default project profiles/images)
- write default config + setup.sh if missing, never overwrite
- create the shared state dir
- warn if nvidia-container-toolkit is missing and IBX_GPU=nvidia

## Design

Shared state dir: ~/.local/share/ibx/state/<path relative to $HOME>. ONE state dir shared by all boxes, so login once works everywhere and nuke keeps it. Sessions/history are shared too, like several terminals on one machine.

Persist list defaults: ~/.claude ~/.config/opencode ~/.local/share/opencode ~/.local/state/opencode ~/.opencode ~/.local/share/claude ~/.local/bin ~/.pi/agent ~/.ssh ~/.config/incus ~/.config/git
- Only directories. Tools write files via temp+rename, which breaks single-file bind mounts. Move files into dirs instead: CLAUDE_CONFIG_DIR=~/.claude for .claude.json, ~/.config/git/config instead of ~/.gitconfig.
- ~/.local/bin is persisted because claude/pi launchers are symlinks there.
- ~/.cache and ~/.npm are NOT persisted (regenerable junk).


## Notes

**2026-12-05T22:12:50Z**

Implemented. Verified by test/smoke.sh: config/setup.sh written once and never overwritten, state dir 0700, existing project reused, GPU toolkit warning. NOT verified: creating a new project (features.images=false, features.profiles=false) because the dev cert is restricted to project clanker. First real check: ibx init on the host.

**2026-12-05T23:51:58Z**

Changed: ~/.local/bin is no longer persisted (collects junk from pip/npm/agents). Default setup.sh installs opencode/pi/claude as the user if missing, else just recreates the ~/.local/bin launchers from the persisted installs. setup.sh runs with incus exec -T so installers that prompt via /dev/tty skip their questions. Verified by smoke test: all three run after create and after nuke, nuke does not reinstall (version counts unchanged). 35/35 pass.

**2026-12-06T00:57:53Z**

ibx init worked on the host: project ibx was created and mainbox runs with root disk + network from the default profile.
