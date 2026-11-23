#!/usr/bin/env bash
# Co-op over a real ENet connection: a headless host and two headless guests on localhost
# (tools/coop_probe.gd). The first guest plays the loop and leaves; the second joins mid-game.
set -uo pipefail
cd "$(dirname "$0")/.."
port="${1:-24590}"
run() { godot --headless --fixed-fps 60 -s tools/coop_probe.gd -- --role="$1" --port="$port" 2>&1 | while IFS= read -r l; do printf "[%s %(%T)T] %s\n" "$1" -1 "$l"; done; }

run host &
host_pid=$!
sleep 2
run guest
guest=$?
sleep 1
run rejoin
rejoin=$?
wait "$host_pid"
host=$?
echo "coop_check: host=$host guest=$guest rejoin=$rejoin"
[ "$host" -eq 0 ] && [ "$guest" -eq 0 ] && [ "$rejoin" -eq 0 ]
