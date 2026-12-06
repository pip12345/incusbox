---
id: ibx-tmla
status: closed
deps: []
links: []
created: 2026-12-06T00:00:08Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# ibx set: selected box

ibx set NAME stores the selected box in ~/.local/state/ibx/selected. ibx set without NAME prints it. Every box command takes NAME optionally and falls back to the selection; without either it errors with a hint. ibx open takes its command after -- (ibx open [NAME] [-- CMD...]) so a command can't be mistaken for a box name. mount/unmount: one arg = PATH, two = NAME PATH. list marks the selection with *. rm clears the selection if it deletes the selected box. create does not select automatically.


## Notes

**2026-12-06T00:00:08Z**

Verified by smoke test (40/40): no-selection error, set unknown box refused, set/show, mount/open/nuke/unmount/rm via selection, list marker, rm clears selection.

**2026-12-06T00:04:07Z**

Simplified: box commands no longer take a NAME at all; they always use the selected box. Only create NAME and set NAME take a name. open takes no arguments and runs IBX_CMD; ibx exec -- CMD... runs anything else (same mounted-cwd rule). Smoke test 43/43.

**2026-12-06T00:05:50Z**

Removed ibx open and IBX_CMD. Run agents with ibx exec -- opencode (or claude, pi). Smoke test 41/41.
