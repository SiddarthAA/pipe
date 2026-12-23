#!/usr/bin/env bash
# End-to-end check on one machine. Two fake computers, each with its own
# PipeWire and no real sound hardware: the laptop plays a 440 Hz tone, and the
# remote should hear it. Needs PipeWire, sshd and ffmpeg. Your mic isn't touched.
set -uo pipefail
cd "$(dirname "$0")/.." || exit
systemctl --user --quiet is-active pipe-mic && { echo "run 'pipe down' first"; exit 1; }

t=$(mktemp -d) fails=0
trap './bin/pipe down >/dev/null; systemctl --user stop pipe-test-{laptop,remote,sshd} 2>/dev/null; rm -rf "$t"' EXIT
check() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fails=1; fi; }
soon() { for _ in {1..60}; do eval "$1" && return; sleep .5; done; return 1; }

computer() { # <name> <sound to play>
  mkdir -p -m 700 "$t/$1"/{run,cfg/wireplumber/{main,bluetooth}.lua.d}
  echo 'alsa_monitor.enabled = false' >"$t/$1/cfg/wireplumber/main.lua.d/51-off.lua"
  echo 'bluez_monitor.enabled = false' >"$t/$1/cfg/wireplumber/bluetooth.lua.d/51-off.lua"
  ffmpeg -loglevel error -f lavfi -i "$2" -t 600 -ar 48000 "$t/$1/sound.wav"
  systemd-run --user --quiet --collect --unit="pipe-test-$1" -E XDG_RUNTIME_DIR="$t/$1/run" \
    -E XDG_CONFIG_HOME="$t/$1/cfg" -E XDG_STATE_HOME="$t/$1/state" dbus-run-session -- bash -c '
      pipewire & sleep 1; wireplumber & pipewire-pulse & sleep 2
      pactl load-module module-null-sink sink_name=own
      pactl set-default-sink own; pactl set-default-source own.monitor
      paplay "$0"' "$t/$1/sound.wav"
}
computer laptop "${PIPE_TEST_SOUND:-sine=frequency=440}"
computer remote "anullsrc"

# private sshd for the remote, with a throwaway key
ssh-keygen -q -t ed25519 -N '' -f "$t/key"
printf '%s\n' "Port 2299" "ListenAddress 127.0.0.1" "HostKey $t/key" "PidFile none" \
  "AuthorizedKeysFile $t/key.pub" "StrictModes no" "SetEnv XDG_RUNTIME_DIR=$t/remote/run" >"$t/sshd"
printf '%s\n' "Host fake-remote" "HostName 127.0.0.1" "Port 2299" "IdentityFile $t/key" \
  "IdentitiesOnly yes" "StrictHostKeyChecking no" "UserKnownHostsFile /dev/null" "LogLevel ERROR" >"$t/ssh"
systemd-run --user --quiet --collect --unit=pipe-test-sshd /usr/sbin/sshd -D -f "$t/sshd"
mkdir "$t/bin"; printf '#!/bin/sh\nexec /usr/bin/ssh -F %s "$@"\n' "$t/ssh" >"$t/bin/ssh"
chmod +x "$t/bin/ssh"
export PATH=$t/bin:$PATH PIPE_HOST=fake-remote
laptop=(env "PULSE_SERVER=unix:$t/laptop/run/pulse/native") remote=(env "XDG_RUNTIME_DIR=$t/remote/run")
for c in 'remote' 'laptop'; do
  soon '[[ $(declare -n e=$c; "${e[@]}" pactl get-default-source 2>/dev/null) == own.monitor ]]' ||
    { echo "the fake $c didn't start"; exit 1; }
done

pipe() { "${laptop[@]}" ./bin/pipe "$@" >/dev/null; }
mic() { "${remote[@]}" pactl get-default-source; }
screen() { # <keys, as a shell script>: run the live screen in a terminal
  timeout 12 script -qec "stty cols 80 rows 24; ${laptop[*]} ./bin/pipe; stty -a" /dev/null < <(eval "$1")
}
pitch() { # what an app on the remote records from its default mic
  timeout 3 "${remote[@]}" arecord -q -D default -t raw -f S16_LE -r 8000 -c 1 2>/dev/null | od -An -v -td2 -w2 |
    awk '{ if (NR > 8000) { n++; if (p < 0 && $1 >= 0) z++ } p = $1 } END { print n ? int(z * 8000 / n + .5) : 0 }'
}
shopt -s extglob
aligned() { # <columns>: every line of the card ends in the same column
  local line width=''
  while IFS= read -r line; do
    line=${line//$'\e['*([0-9;?])[a-zA-Z]/} line=${line%$'\r'}
    [[ $line == *[╮│╯] ]] || continue
    : "${width:=${#line}}"
    ((${#line} == width && width <= $1)) || return 1
  done < <(script -qec "stty cols $1 rows 24; ./bin/pipe -h" /dev/null </dev/null)
  [[ -n $width ]]
}
[[ ${1-} == --setup-only ]] && return

check "status says off before up"        '! pipe status'
check "up connects"                      'pipe up'
check "status says live"                 'pipe status'
check "default mic is the laptop"        '[[ $(mic) == pipe_mic ]]'
hz=$(pitch)
check "the tone arrives ($hz Hz)"        '((hz > 430 && hz < 450))'
pkill -f "ssh -F $t/ssh.*ExitOnForward"
check "a dropped connection is noticed"  'soon "! pipe status"'
check "it reconnects by itself"          'soon "pipe status"'
hz=$(pitch)
check "the tone is back ($hz Hz)"        '((hz > 430 && hz < 450))'
out=$(screen 'sleep 2; stty -F "/dev/$(ps -o tty= -p "$(pgrep -f "bash ./bin/pipe$" | head -1)")" cols 46 rows 18; sleep 1.5; printf q; sleep 1')
check "the live screen hears it"         '[[ $out == *"hearing you"* ]]'
redrawn=${out##*$'\e[2J'}
check "it survives a window resize"      '[[ $redrawn == *"hearing you"* ]]'
check "a key closes it cleanly"          '[[ $out == *" echo "* && $out == *" icanon "* ]]'
check "closing leaves the mic on"        'pipe status'
out=$(screen 'sleep 1.5; pipe down; sleep 2')
check "down turns it off"                '! pipe status'
check "the live screen closes itself"    '[[ $out == *"mic is off"* && $out == *" icanon "* ]]'
check "own mic is restored"              'soon "[[ \$(mic) == own.monitor ]]"'
check "pipe on its own is status"        '[[ $(./bin/pipe) == "$(./bin/pipe status)" ]]'
check "-h works, a typo doesn't"         './bin/pipe -h >/dev/null && ! ./bin/pipe start >/dev/null'
check "the borders line up"              'aligned 40 && aligned 60 && aligned 80 && aligned 200'
PIPE_HOST=nowhere.invalid
check "an unreachable host fails"        '! pipe up && ! pipe status'
PIPE_HOST=192.0.2.1 # never answers
check "ctrl-c while connecting stops it" '! timeout -s INT 1 ./bin/pipe up >/dev/null && ! pipe status'
exit $fails
