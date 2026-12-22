#!/usr/bin/env bash
# Runs this tree in the Windows Godot, on the real GPU driver. WSL's own GPU driver (Mesa d3d12) tears
# skinned meshes: people's faces and clothes turn into streaks. Always silent. It runs a mirror on the
# Windows disk, refreshed with only what changed; the arguments are Godot's, and WSL paths in them
# (/tmp/a.png, --out=/tmp/base) are rewritten for Windows.
#   tools/godot_win.sh [godot args...]         off-screen, for shots
#   GODOT_WINDOW=1 tools/godot_win.sh -- --slice    in a normal window, to play
#   NO_SYNC=1 skips refreshing the mirror, for runs started side by side
set -uo pipefail
cd "$(dirname "$0")/.."
godot=${WIN_GODOT:-/mnt/c/Users/${WIN_USER:-$USER}/Desktop/Overrun/Godot_v4.7.2-stable_win64.exe}
[ -x "$godot" ] || { echo "godot_win.sh: no Windows Godot at $godot (set WIN_GODOT)" >&2; exit 1; }
mirror=/mnt/c/Users/${WIN_USER:-$USER}/AppData/Local/come-up-v5-mirror
args=()
for a in "$@"; do
	case $a in
		/*) a=$(wslpath -w "$a") ;;
		--*=/*) a="${a%%=*}=$(wslpath -w "${a#*=}")" ;;
	esac
	args+=("$a")
done
if [ "${NO_SYNC:-0}" != 1 ]; then
	mkdir -p "$mirror"
	rsync -a --delete --exclude=.git --exclude=/.claude --exclude=/build ./ "$mirror/" || exit 1
	printf '[audio]\ndriver/driver="Dummy"\n' > "$mirror/override.cfg"
	[ "${GODOT_WINDOW:-0}" = 1 ] || printf '[display]\nwindow/size/initial_position_type=0\nwindow/size/initial_position=Vector2i(-6000, -6000)\nwindow/size/no_focus=true\n' >> "$mirror/override.cfg"
fi
project=$(wslpath -w "$mirror")
cd "$(dirname "$godot")" || exit 1
"$godot" --path "$project" --audio-driver Dummy "${args[@]}" 2>&1 | tr -d '\r'
exit "${PIPESTATUS[0]}"
