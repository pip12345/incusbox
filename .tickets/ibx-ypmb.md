---
id: ibx-ypmb
status: closed
deps: [ibx-hwoj]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# ibx create / nuke / provision

create NAME:
1. incus init IMAGE NAME (no start, devices go on first)
2. one disk device per persisted dir: source=state dir, path=same path in box, shift=true
3. environment.CLAUDE_CONFIG_DIR, security.nesting=true, GPU (see GPU ticket)
4. start, wait for network
5. provision

nuke NAME: stop, incus rebuild IMAGE NAME, start, provision. Rebuild keeps devices + config, so persisted dirs and mounts come back automatically.

provision:
- create group + user with host name/uid/gid/home, bash shell
- passwordless sudoers drop-in
- add user to video/render groups
- chown $HOME and parent dirs that incus created for mount points (they come out root-owned)
- /etc/profile.d/ibx.sh: PATH += ~/.local/bin ~/.opencode/bin
- run setup.sh as root

## Design

incus is the single owner of box state. ibx keeps no mount list or records of its own. That's why nuke = rebuild (keeps devices) rather than delete + recreate.


## Notes

**2026-12-05T22:12:50Z**

Implemented and verified by test/smoke.sh with a uid-1001 user: user/sudo/profile env, mount-parent ownership, setup.sh, nuke keeps persisted state and mounts and recreates the user. apply_config resyncs persisted dirs and GPU on create and nuke. Fix during testing: incus config unset fails on unset keys (unset_key helper).
