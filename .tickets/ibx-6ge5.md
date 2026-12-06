---
id: ibx-6ge5
status: in_progress
deps: [ibx-ypmb]
links: []
created: 2026-12-05T22:05:52Z
type: task
priority: 1
assignee: pip
parent: ibx-fmco
---
# NVIDIA GPU in every box

Host: RTX 5070 Ti on proprietary driver 620.73.04, plus an AMD iGPU (Radeon 610M).
Pass only the NVIDIA card (gpu device, vendorid=10de). nvidia.runtime=true + nvidia.driver.capabilities=all so incus injects host driver libs. The box never installs a driver, so host driver updates cannot break it.
Host needs nvidia-container-toolkit (incus resource info shows empty CUDA fields, suggesting it is missing). ibx init checks and tells the user.


## Notes

**2026-12-05T22:12:50Z**

Implemented. Verified: create fails before creating anything when the toolkit is missing, with install instructions. NOT verified: a running box with nvidia.runtime=true (host has no toolkit yet).

**2026-12-06T00:57:53Z**

On the host the toolkit is now installed: mainbox has /dev/nvidia*, renderD129 and an injected nvidia-smi. But nvidia-smi fails with 'Failed to initialize NVML: Unknown Error', also as root. Not investigated yet.
