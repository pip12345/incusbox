# ibx

Disposable incus boxes for coding agents. One bash script, run on the host.

- Inside a box you exist as yourself (same name, uid, gid, home path) with passwordless sudo.
- Agent state (logins, sessions, harness installs) lives on the host in `~/.local/share/ibx/state` and is shared by all boxes.
- `ibx nuke` gives a box a fresh OS. State and mounts survive.

## Install

Requires incus access (for example membership in `incus-admin`).

```sh
cp ibx ~/.local/bin/
ibx init
```

`ibx init` writes `~/.config/ibx/config` and `~/.config/ibx/setup.sh`. Edit them to change the image, the persisted directories, the packages a box gets, or GPU passthrough.

GPU passthrough (`IBX_GPU=nvidia`, the default) needs `nvidia-container-toolkit` on the host. `ibx init` tells you how to install it.

## Use

```sh
ibx create work
ibx set work                        # all other commands use this box
ibx mount ~/code/foo
cd ~/code/foo && ibx exec -- opencode   # run an agent (or anything) here
ibx shell                           # login shell
ibx ssh git@github.com              # log in on the host, share that login until Ctrl-C
ibx nuke                            # fresh OS, keeps state and mounts
```

Run `ibx help` for all commands.

## Testing

`test/smoke.sh` runs an end-to-end test against real incus from inside a container whose incus client is trusted by the host. See the comments in `test/smoke.sh` and `test/incus`.

`test/ssh.sh` tests `ibx ssh` without incus, using a fake incus and a local sshd. Run it inside a disposable box. See its header for what it touches.
