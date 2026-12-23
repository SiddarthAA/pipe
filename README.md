# pipe

Talk to Claude Code on a remote machine using your laptop's mic.

```
$ pipe up

  ● chutney ━━━━━━━━━━━━━━▸ shawarma   mic is live
  use /voice in claude · pipe down to stop
```

| | |
|---|---|
| `pipe up` | connect the mic and keep it connected in the background |
| `pipe status` | see if it's live, with a level meter |
| `pipe down` | disconnect, and give the remote its own mic back |

## Install

On the laptop:

```sh
mkdir -p ~/.local/bin
scp shawarma:Desktop/sidd/pipe/pipe ~/.local/bin/
```

Nothing to install on the remote. To use a different one, set `PIPE_HOST` to
whatever you'd pass to `ssh`.

**Laptop:** Linux with systemd and PipeWire or PulseAudio, and SSH key login.
**Remote:** Linux with PipeWire or PulseAudio, `pactl` and `parec`.

## How it works

`pipe up` starts a user service on the laptop that holds one SSH connection.
It shares the laptop's audio socket with the remote, which adds it as a mic and
makes it the default. If the connection drops, the remote goes back to its own
mic within about 20 seconds, and the laptop keeps trying to reconnect.

While it's up, any program running as you on the remote can listen to the
laptop's mic. It stays up until `pipe down`, or until you log out or reboot.

## Test

`./test.sh` runs the whole thing on one machine, with a fake laptop playing a tone.
