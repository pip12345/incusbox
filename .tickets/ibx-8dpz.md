---
id: ibx-8dpz
status: closed
deps: [ibx-ypmb]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# ibx mount / unmount

mount NAME PATH [--ro]: disk device m-<slug>, source=PATH, path=same absolute PATH, shift=true, readonly=true with --ro. Hotplugs into a running box. Chown parent dirs incus created inside the box.
unmount NAME PATH: remove that device.
Same path inside and out so paths in agent output are valid on the host.


## Notes

**2026-12-05T22:12:50Z**

Implemented and verified: files made in the box are owned by the user on the host; unmount works. Refuses mounting $HOME or its ancestors (would hide the box home and persisted dirs).
