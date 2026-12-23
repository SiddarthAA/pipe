<div align="center">

<img src="assets/icon.png" width="128" alt="">

# pipe

**Talk to Claude Code on your server, using the mic on your laptop.**

![Bash](https://img.shields.io/badge/bash-1a1b26?style=flat-square&logo=gnubash&logoColor=af87ff)
![Linux](https://img.shields.io/badge/linux-1a1b26?style=flat-square&logo=linux&logoColor=af87ff)
![PipeWire and PulseAudio](https://img.shields.io/badge/pipewire%20%C2%B7%20pulseaudio-1a1b26?style=flat-square)
[![MIT license](https://img.shields.io/badge/license-MIT-1a1b26?style=flat-square&labelColor=1a1b26&color=1a1b26)](LICENSE)

<br>

<img src="assets/demo.gif" width="720" alt="Turning the mic on, talking while a pixel cat sings along, then turning it off">

</div>

<br>

Claude Code's `/voice` listens to the machine it runs on. Over SSH, that's a
server in another room, and it can't hear you. `pipe` makes your laptop's mic
show up on the server, so `/voice` just works.

## Install

On your laptop:

```sh
git clone https://github.com/SiddarthAA/pipe.git
cd pipe
make install
```

Then tell it which server to use, in your shell's config file. This is whatever
you'd type after `ssh`. Without it, `pipe` uses `shawarma`.

```sh
export PIPE_HOST=my-server
```

There's nothing to install on the server.

## Use

| Command | What it does |
|:--|:--|
| `pipe up` | Turn the mic on. It stays on in the background. |
| `pipe down` | Turn it off. The server goes back to its own mic. |
| `pipe` | See if it's on and if it hears you. Same as `pipe status`. |

Once it's on, use `/voice` in Claude Code on the server.

<table align="center">
<tr>
<td align="center"><img src="assets/off.png" width="112" alt="Sleeping cat"></td>
<td align="center"><img src="assets/connecting.png" width="112" alt="Cat lifting a paw"></td>
<td align="center"><img src="assets/listening.png" width="112" alt="Cat in headphones"></td>
<td align="center"><img src="assets/talking.png" width="112" alt="Cat singing"></td>
<td align="center"><img src="assets/offline.png" width="112" alt="Worried cat"></td>
</tr>
<tr>
<td align="center">Off</td>
<td align="center">Connecting</td>
<td align="center">Listening</td>
<td align="center">Hearing you</td>
<td align="center">Can't connect</td>
</tr>
</table>

## How it works

<div align="center">
<img src="assets/how-it-works.svg" width="830" alt="You talk into your laptop, pipe carries it over one SSH connection, and /voice hears you in Claude Code on your server">
</div>

<br>

`pipe up` shares your laptop's mic over SSH, and the server uses it as its default
mic.

- **Reconnects by itself** after sleep or a dropped network.
- **Cleans up after itself.** If your laptop disappears, the server goes back to
  its own mic within about 20 seconds.
- **Private.** Everything goes through SSH, and no network ports are opened.

> [!IMPORTANT]
> While the mic is on, any program running as you on the server can listen to it.
> It stays on until you run `pipe down`, log out or reboot.

## Requirements

- **Laptop:** Linux with systemd, PipeWire or PulseAudio, and SSH key login to the server.
- **Server:** Linux with PipeWire or PulseAudio, plus `pactl` and `parec`.

## Troubleshooting

**`pipe: command not found`**<br>
Add `~/.local/bin` to your `PATH`, then open a new terminal.

**The cat is worried**<br>
The card says why. Check that `ssh my-server` works without asking for a password.

**The cat hears you, but `/voice` doesn't**<br>
The mic is reaching the server, so the problem is in Claude Code. Restart it and
try `/voice` again.

## Development

```
bin/pipe        the whole tool, in one file
test/test.sh    end-to-end test
assets/         images for this page
```

`make test` runs the real thing between two fake computers on your machine, with
a tone in place of a voice. It doesn't touch your real mic. It needs PipeWire,
`sshd` and `ffmpeg`.

## License

[MIT](LICENSE)
