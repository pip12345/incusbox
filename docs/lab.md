# Fenced incus access for agents (lab project)

An agent in a box sometimes needs incus of its own, for example to build and test containers. This guide sets that up so the agent can manage containers in a separate project, `ibx-lab`, but cannot mount host paths or touch any ibx box.

## Why a separate project

ibx boxes live in the project `ibx`. That project is unrestricted because ibx itself needs host-path mounts, proxy devices (forwards, `ibx ssh`) and GPU passthrough. Project restrictions apply to every client, ibx included, so they cannot go on `ibx`.

Inside a box, incus uses the client certificate in `~/.config/incus`. That directory is in the default `IBX_PERSIST`, so all boxes share one certificate. Whatever that certificate is trusted for, every agent in every box can do. A certificate trusted for the unrestricted `ibx` project can add a disk device with `source=/` to its own box and read or change anything on the host.

The fix is to trust the certificate only for a restricted project. ibx on the host is unaffected because it talks to incus over the local unix socket, not with this certificate.

## Setup

Run steps 1 to 3 on the host.

### 1. Let boxes reach the incus API

Skip this if boxes can already reach incus over the network. Listen on the bridge address so the API is not exposed on other networks:

```sh
incus network get incusbr0 ipv4.address      # for example 192.168.100.1/24
incus config set core.https_address 192.168.100.1:8443
```

### 2. Create the lab project

```sh
incus project create ibx-lab -c restricted=true -c restricted.containers.nesting=allow -c features.images=false
incus profile device add default root disk path=/ pool=default --project ibx-lab
incus profile device add default eth0 nic network=incusbr0 name=eth0 --project ibx-lab
```

A restricted project must have its own profiles, and a new profile is empty. The two `profile device add` lines give it a root disk and a network. Use the pool and network names from `incus profile show default` if yours differ. `features.images=false` shares the image cache with the default project.

`restricted=true` uses incus's restrictive defaults. In this project, containers cannot:

- attach disks that are not backed by a storage pool (no host paths)
- use proxy, GPU or unix-char/unix-block devices
- run privileged

`restricted.containers.nesting=allow` lifts one of those defaults: containers may set `security.nesting=true`, so agents can run incus, Docker or Podman inside them. This stays inside the fence because the containers are still unprivileged.

For an existing lab project, run:

```sh
incus project set ibx-lab restricted.containers.nesting=allow
```

The [incus project docs](https://linuxcontainers.org/incus/docs/main/reference/projects/) list all `restricted.*` keys.

### 3. Trust a certificate for the lab project only

For a new certificate, issue a token on the host:

```sh
incus config trust add ibx-lab --restricted --projects ibx-lab
```

Then, inside any box:

```sh
incus remote add host <token>
incus remote switch host
incus project switch host:ibx-lab
```

To move an existing certificate (for example one trusted for `ibx`), find its fingerprint with `incus config trust list` and change its project list on the host:

```sh
incus config trust show <fingerprint> \
  | sed 's/^  - ibx$/  - ibx-lab/' \
  | incus config trust edit <fingerprint>
```

Then run `incus project switch host:ibx-lab` inside a box.

## Verify

Inside a box, all of these should fail:

```sh
incus info <box> --project ibx                        # User does not have permission
incus init images:fedora/45 fence-test
incus config device add fence-test h disk source=/ path=/host           # forbidden
incus config device add fence-test p proxy bind=instance \
  listen=unix:/x.sock connect=unix:/var/lib/incus/unix.socket           # forbidden
incus profile device add default h disk source=/ path=/host             # forbidden
incus project set ibx-lab restricted=false                              # Certificate is restricted
incus delete -f fence-test
```

## Docker in a lab container

Docker needs nesting, so create the container with it:

```sh
incus launch images:fedora/45 dock -c security.nesting=true
```

For an existing container, run `incus config set <name> security.nesting=true` and restart it.

Inside the container, make Docker use nftables before starting it:

```sh
mkdir -p /etc/docker
echo '{"firewall-backend": "nftables"}' > /etc/docker/daemon.json
```

Without this, Docker uses legacy iptables, which needs the `ip_tables` kernel module. A container cannot load kernel modules, so Docker fails to start with `Module ip_tables not found`. nftables needs no extra module: the host has it loaded already, and each container gets its own rules.

## GPU in a lab container

`restricted=true` blocks GPU devices. To let lab containers use the GPU, run on the host:

```sh
incus project set ibx-lab restricted.devices.gpu=allow
```

A GPU device passes only the GPU's device nodes into the container. It gives no access to host files or sockets, so it does not open a way out of the fence like the keys under [Limits](#limits). It does let lab containers talk to the NVIDIA kernel driver directly, and they share the GPU and its memory with the host and the ibx boxes.

Then add the GPU to a container:

```sh
incus config device add <name> gpu0 gpu gputype=physical vendorid=10de
```

Do not set `nvidia.runtime=true`. With it, incus leaves `/dev/nvidiactl` and `/dev/nvidia-uvm` to the NVIDIA container hook, and the container is not allowed to open them. `nvidia-smi` then fails with `Failed to initialize NVML: Unknown Error`. Without it, incus adds those devices itself.

Instead, install the NVIDIA user-space driver inside the container. Its version must match the host driver, which `cat /proc/driver/nvidia/version` shows. On an Ubuntu image, install `curl kmod pkg-config libglvnd-dev` first. Then, inside the container:

```sh
v=<host driver version>
curl -fsSLO https://download.nvidia.com/XFree86/Linux-x86_64/$v/NVIDIA-Linux-x86_64-$v.run
sh NVIDIA-Linux-x86_64-$v.run --silent --no-kernel-modules --no-x-check --no-nouveau-check --no-systemd
nvidia-smi
```

After a driver update on the host, run the installer again with the new version.

## Limits

Do not loosen the lab project with these keys. Each one gives the agent a way out of the fence:

- `restricted.devices.proxy=allow`: a proxy device can connect to host unix sockets, including the incus socket itself, which gives host root.
- `restricted.devices.disk=allow` without `restricted.devices.disk.paths`: any host path can be mounted.
- `restricted.containers.privilege=allow`: root in a privileged container is root on the host, and with nesting allowed it is even easier to break out.

`test/smoke.sh` needs host-path mounts and proxy devices, so it cannot run from the lab project.

The fence covers incus only. A box can still write to every directory you mounted into it. Treat code an agent wrote there (scripts, Makefiles, git hooks) with the same care as any outside code before running it on the host.
