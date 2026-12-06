---
id: ibx-i98z
status: closed
deps: [ibx-8dpz]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# ibx open / shell

open NAME [CMD...]: start box if stopped, run CMD (default IBX_CMD) as the user with a login env (su -l), forward TERM.
shell NAME: same with interactive bash.
Working dir: $PWD if it is inside one of the box's mounts, else the user's home in the box.
ibx open from a folder that is not mounted: error with a hint to run ibx mount. Never auto-mount: access is only granted explicitly.


## Notes

**2026-12-05T22:12:50Z**

Implemented and verified: open runs as the user in the mounted cwd with CLAUDE_CONFIG_DIR set; open outside mounts is refused with a hint; shell outside mounts lands in home. Interactive TTY use not tested (no TTY in the test run).

**2026-12-06T00:05:50Z**

Superseded: open removed, exec -- CMD runs commands, shell unchanged.
