---
id: ibx-p39k
status: closed
deps: []
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 0
assignee: pip
parent: ibx-fmco
---
# Verify incus mechanics before writing ibx

Check the assumptions the design relies on, in throwaway containers:
- shift=true on a host-path disk device maps host uid N to box uid N.
- incus rebuild keeps devices and environment.* config.
- CLAUDE_CONFIG_DIR=~/.claude makes claude keep .claude.json inside that dir.
- Whether a new project needs features.profiles=false to get a root disk + nic.
- nvidia.runtime=true works (needs nvidia-container-toolkit on host).


## Notes

**2026-12-05T22:07:47Z**

Results (tested in throwaway container ibxt-mech, project clanker, incus 7.7):
- shift=true works: host /etc/passwd (host uid 0) shows as uid 0 in the box.
- The dev container's rootfs is stored unshifted (volatile.last_state.idmap=[]), so a uid-1000 file inside the dev container is a host-uid-1000 file on disk. Tests can mount dev-container paths via their host path and get faithful ownership.
- incus rebuild keeps all devices and environment.* config, and wipes the rootfs (users gone).
- CLAUDE_CONFIG_DIR=X: claude writes X/.claude.json and nothing in $HOME.
- gpu device vendorid=10de passes /dev/nvidia* and renderD129 without any toolkit.
- nvidia.runtime=true fails: 'The NVIDIA container tools couldn't be found' -> host lacks nvidia-container-toolkit.
- Not testable from here: new project defaults (cert restricted to clanker). Proxy devices (clanker has restricted.devices.proxy unset = block).
- environment.* only reaches the incus exec process. Su -l resets env. So box env (PATH, CLAUDE_CONFIG_DIR, SSH_AUTH_SOCK) goes in /etc/profile.d/ibx.sh, not environment.*.
