# ibx

Disposable incus boxes for coding agents. One bash script, run on the host.

## Features

- Your user in the box has the same name, uid, gid and home path as on the host, with passwordless sudo.
- Agent logins, sessions and installs live on the host and are shared by all boxes.
- `ibx mount ~/code/foo` shares that host directory with the box, where it also appears as `~/code/foo`. Paths in agent sessions, logs and error messages match on both sides.
- `ibx nuke` gives a box a fresh OS. State, mounts and forwards survive.
- `ibx forward 5173` makes port 5173 in the box reachable at `localhost:5173` on the host.
- `ibx ssh user@host` logs in on the host and lets the box use that login until you press Ctrl-C. Your keys stay on the host.
- A bare `ibx` opens an fzf picker over the box's mounts.
- Boxes share your Wayland display, so you can paste images into agents and Wayland apps in a box open windows on your desktop. Any program in the box can also read and replace your clipboard. Set `IBX_WAYLAND=no` in the config to turn this off, for example on a host without a desktop.
- Boxes share your desktop's audio (PipeWire and PulseAudio), so apps in a box play through your speakers. Any program in the box can also record your microphone. Set `IBX_AUDIO=no` in the config to turn this off.

## Install

Requires incus access (for example membership in `incus-admin`).

```sh
cp ibx ~/.local/bin/
ibx init
echo 'eval "$(ibx completion)"' >>~/.bashrc   # optional: tab completion
```

The mount picker (a bare `ibx`) needs [fzf](https://github.com/junegunn/fzf), for example `sudo dnf install fzf`. Everything else works without it.

`ibx init` writes `~/.config/ibx/config` and `~/.config/ibx/setup.sh`. Edit them with `ibx edit` and `ibx edit setup` to change the image, the persisted directories, the packages a box gets, or GPU passthrough.

Config changes reach a box when you run `ibx apply`, which restarts the box and keeps its OS. Changes to the image and to `setup.sh` need `ibx nuke`. A plain start never changes a box's config.

GPU passthrough (`IBX_GPU=nvidia`, the default) needs `nvidia-container-toolkit` on the host. `ibx init` tells you how to install it.

## Use

```sh
ibx create work
ibx set work                        # all other commands use this box
ibx mount ~/code/foo                # share a dir (--ro: read-only, no path: $PWD)
cd ~/code/foo && ibx exec -- opencode   # run an agent (or anything) in a mounted dir
ibx shell                           # login shell, in $PWD if it is mounted
ibx                                 # pick a mount: enter = shell there, ctrl-d = unmount
ibx forward 5173                    # localhost:5173 on the host reaches the box
ibx ssh user@host                   # log in on the host, share that login until Ctrl-C
ibx apply                           # restart with the current config, keeps the OS
ibx nuke                            # fresh OS, keeps state, mounts and forwards
```

`ibx forward` connects to `127.0.0.1` inside the box. A server that listens only on `::1` (some dev servers do when told `localhost`) is not reachable. Start it with `--host 127.0.0.1` in that case.

Run `ibx help` for all commands.

Agents in boxes share one incus client certificate. To let them manage containers without access to host paths or ibx boxes, see [docs/lab.md](docs/lab.md).

## Testing

`test/smoke.sh` runs an end-to-end test against real incus from inside a container whose incus client is trusted by the host. See the comments in `test/smoke.sh` and `test/incus`.

`test/nested.sh` runs that smoke test without touching your boxes: it sets up a container with its own incus inside and runs the test there. It needs a project that allows nesting, such as the lab project from [docs/lab.md](docs/lab.md), so it works from inside a box.

`test/ssh.sh` tests `ibx ssh` without incus, using a fake incus and a local sshd. Run it inside a disposable box. See its header for what it touches.
