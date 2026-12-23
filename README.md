# pipe

Talk to Claude Code on a remote machine using your laptop's mic.

![A pixel cat in headphones, singing, next to a glowing level bar and the words: hearing you](cat.png)

| | |
|---|---|
| `pipe up` | turn the mic on, and keep it on in the background |
| `pipe down` | turn it off, and give the remote its own mic back |
| `pipe status` | see if it's on, and if it hears you |

`pipe` on its own is the same as `pipe status`. The cat sleeps while the mic is
off, and talks when it hears you. Once it's on, use `/voice` in Claude Code on
the remote.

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

Turning it on starts a user service on the laptop that holds one SSH connection.
It shares the laptop's audio socket with the remote, which adds it as a mic and
makes it the default. If the connection drops, the remote goes back to its own
mic within about 20 seconds, and the laptop keeps trying to reconnect.

While it's on, any program running as you on the remote can listen to the
laptop's mic. It stays on until you turn it off, log out or reboot.

## Test

`./test.sh` runs the whole thing on one machine, between two fake computers.
It doesn't touch your real mic.
