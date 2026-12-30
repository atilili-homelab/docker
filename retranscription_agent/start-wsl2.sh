#!/usr/bin/env bash
# Restart the agent on a machine without systemd. Run it at boot, as the user of
# Podman, from the folder that holds the compositions.
set -euo pipefail
cd "$(dirname "$0")"
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
socket=$XDG_RUNTIME_DIR/podman/podman.sock

if [[ -d /run/systemd/system ]]; then
    echo "systemd is running: use podman.socket and podman-restart instead" >&2
    exit 1
fi

# Without systemd, nothing empties this folder at boot. Podman would take its
# former containers for running and refuse to start them.
if ! pgrep -u "$(id -u)" '^(conmon|podman)' > /dev/null; then
    rm -rf "$XDG_RUNTIME_DIR"/{libpod,crun,netns,podman}
fi

ping=(curl -fs -o /dev/null --unix-socket "$socket" http://podman/_ping)
if ! "${ping[@]}"; then
    mkdir -p "${socket%/*}"
    # Podman refuses to listen on a socket left by a killed service.
    rm -f "$socket"
    setsid podman system service --time=0 "unix://$socket" < /dev/null > /dev/null 2>&1 &
    "${ping[@]}" --retry 10 --retry-delay 1 --retry-all-errors || {
        echo "The Podman socket does not answer" >&2
        exit 1
    }
fi

# Keep this last: a container that cannot start must not prevent the socket.
# After a boot, Podman gives the containers that were running the state "created"
# and leaves those stopped on purpose "exited".
podman ps --all --quiet --filter status=created \
    --filter "label=com.docker.compose.project.working_dir=$PWD" |
    xargs --no-run-if-empty podman start
