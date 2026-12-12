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

**2026-12-12T14:51:30Z**

Root cause of the NVML error: an Incus 7.7.0 bug, not ibx (upstream lxc/incus#4543). 7.7 enables the devices cgroup (deny-all) for unprivileged containers too. With nvidia.runtime=true, Incus leaves /dev/nvidiactl, nvidia-modeset and nvidia-uvm* to the NVIDIA hook, which bind-mounts them with --no-cgroups, so nothing allows them. Seen in mainbox (host on 7.7): /dev/nvidia0 and renderD129 open, nvidiactl gives EPERM despite mode 0666. GL apps (Blender) fall back to llvmpipe.
Fixed upstream on 2026-11-30 ("incusd/device/gpu: Allow the NVIDIA runtime devices on physical GPUs"), expected in Incus 7.8. Not in any release as of today. Plan: no ibx change. Upgrade the host to 7.8, restart the box, check nvidia-smi.

Open question for after the upgrade: the hook injects libEGL_nvidia/libGLX_nvidia but no glvnd vendor JSON (egl_vendor.d/10_nvidia.json), no Vulkan nvidia_icd.json and no libnvidia-egl-wayland/egl-gbm. If GL apps still pick Mesa once nvidiactl opens, the box needs those, set up by ibx when IBX_GPU=nvidia. Not verified, because the GPU cannot be tested until the cgroup fix lands.
