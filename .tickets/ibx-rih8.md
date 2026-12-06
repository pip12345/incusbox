---
id: ibx-rih8
status: open
deps: []
links: []
created: 2026-12-05T22:12:50Z
type: task
priority: 0
assignee: pip
parent: ibx-fmco
---
# Verify ibx on the real host

Things only testable on the host:
1. ibx init creates project ibx and boxes get root disk + network from the default profile.
2. Install nvidia-container-toolkit, then ibx create: nvidia-smi works in the box.
3. ibx ssh: ssh -T git@github.com from the box works while shared and fails after Ctrl-C. Also kill -9 the ibx ssh process and check the next ibx command removes the share.
4. Interactive ibx open / ibx shell (TTY, colors).


**2026-12-06T00:57:53Z**

1 done (project creation). 2 partly: runtime injects libs, NVML fails (see ibx-6ge5). 3 (ibx ssh) and 4 (interactive use) still to check.
