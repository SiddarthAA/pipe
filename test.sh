#!/usr/bin/env bash
# End-to-end check. Plays a 440 Hz tone into a fake laptop, pipes it to this
# machine through a private sshd, and records it from the default mic.
# Needs PipeWire, sshd and ffmpeg. Borrows this machine's default mic for ~30s.
set -uo pipefail
cd "$(dirname "$0")" || exit
systemctl --user --quiet is-active pipe-mic && { echo "run 'pipe down' first"; exit 1; }

t=$(mktemp -d) own=$(pactl get-default-source) fails=0
trap './pipe down >/dev/null; systemctl --user stop pipe-test-laptop pipe-test-sshd 2>/dev/null; rm -rf "$t"' EXIT
check() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fails=1; fi; }
soon() { for _ in {1..60}; do eval "$1" && return; sleep .5; done; return 1; }
freq() { # pitch heard by an app that records from the default mic
  timeout 3 arecord -q -D default -t raw -f S16_LE -r 8000 -c 1 2>/dev/null | od -An -v -td2 -w2 |
    awk '{ if (NR > 8000) { n++; if (p < 0 && $1 >= 0) z++ } p = $1 } END { print n ? int(z * 8000 / n + .5) : 0 }'
}

# fake laptop: its own PipeWire, with no access to real sound hardware
mkdir -p -m 700 "$t"/{run,bin,cfg/wireplumber/{main,bluetooth}.lua.d}
echo 'alsa_monitor.enabled = false' >"$t/cfg/wireplumber/main.lua.d/51-off.lua"
echo 'bluez_monitor.enabled = false' >"$t/cfg/wireplumber/bluetooth.lua.d/51-off.lua"
ffmpeg -loglevel error -f lavfi -i sine=frequency=440:duration=600:sample_rate=48000 "$t/tone.wav"
systemd-run --user --quiet --collect --unit=pipe-test-laptop -E XDG_RUNTIME_DIR="$t/run" \
  -E XDG_CONFIG_HOME="$t/cfg" -E XDG_STATE_HOME="$t/state" dbus-run-session -- bash -c '
    pipewire & sleep 1; wireplumber & pipewire-pulse & sleep 2
    pactl load-module module-null-sink sink_name=fake
    pactl set-default-sink fake; pactl set-default-source fake.monitor
    paplay "$0"' "$t/tone.wav"

# private sshd with a throwaway key
ssh-keygen -q -t ed25519 -N '' -f "$t/key"
printf '%s\n' "Port 2299" "ListenAddress 127.0.0.1" "HostKey $t/key" "PidFile none" \
  "AuthorizedKeysFile $t/key.pub" "StrictModes no" >"$t/sshd"
printf '%s\n' "Host fake-remote" "HostName 127.0.0.1" "Port 2299" "IdentityFile $t/key" \
  "IdentitiesOnly yes" "StrictHostKeyChecking no" "UserKnownHostsFile /dev/null" "LogLevel ERROR" >"$t/ssh"
systemd-run --user --quiet --collect --unit=pipe-test-sshd /usr/sbin/sshd -D -f "$t/sshd"
printf '#!/bin/sh\nexec /usr/bin/ssh -F %s "$@"\n' "$t/ssh" >"$t/bin/ssh"
chmod +x "$t/bin/ssh"
export PATH=$t/bin:$PATH PIPE_HOST=fake-remote
sleep 5
pipe() { PULSE_SERVER=unix:$t/run/pulse/native ./pipe "$@" >/dev/null; }
ours='[[ $(pactl get-default-source) == "$own" ]]'

check "status says off before up"       '! pipe status'
check "up connects"                     'pipe up'
check "status says live"                'pipe status'
check "default mic is the laptop"       '[[ $(pactl get-default-source) == pipe_mic ]]'
hz=$(freq)
check "the tone arrives ($hz Hz)"       '((hz > 430 && hz < 450))'
screen=$(timeout 8 script -qec "env PULSE_SERVER=unix:$t/run/pulse/native ./pipe status; stty -a" /dev/null < <(sleep 3; echo; sleep 1))
check "the level meter hears it"        '[[ $screen == *"hearing you"* ]]'
check "a key exits it cleanly"          '[[ $screen == *" echo "* && $screen == *" icanon "* ]]'
pkill -f "ssh -F $t/ssh.*ExitOnForward"
check "a dropped connection is noticed" 'soon "! pipe status"'
check "it reconnects by itself"         'soon "pipe status"'
hz=$(freq)
check "the tone is back ($hz Hz)"       '((hz > 430 && hz < 450))'
check "down disconnects"                'pipe down && ! pipe status'
check "own mic is restored"             'soon "$ours"'
check "nothing is left behind"          'soon "! pactl list short sources | grep -q pipe_mic && ! compgen -G \"/tmp/pipe-*.sock\" >/dev/null"'
PIPE_HOST=nowhere.invalid
check "an unreachable host fails"       '! pipe up && ! pipe status'
PIPE_HOST=192.0.2.1 # never answers
check "ctrl-c while connecting stops it" '! timeout -s INT 1 ./pipe up >/dev/null && ! pipe status'
exit $fails
