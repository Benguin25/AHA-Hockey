#!/bin/bash
# Double-click to play on a Mac. The same as play.bat on Windows.
cd "$(dirname "$0")" || exit 1

private="assets/private"
private_repo="https://github.com/Benguin25/AHA-Hockey-private.git"

# The captured animations have a private repo of their own.
get_animations() {
	if [ -d "$private/.git" ]; then
		git -C "$private" pull --ff-only --quiet
	elif [ -e "$private" ]; then
		echo "$private is not linked to GitHub, so it was left as it is."
	else
		git clone --quiet "$private_repo" "$private"
	fi
}

# Whatever goes wrong here, the game still starts with what is on this Mac.
update_game() {
	export GIT_TERMINAL_PROMPT=0
	echo "Getting the newest version..."
	git pull --ff-only --quiet || echo "Could not update the game. Starting the version on this Mac."
	get_animations && return
	# Finder does not know where Homebrew puts things.
	export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
	if ! command -v gh >/dev/null; then
		echo "Could not get the animations. If you are online: install GitHub's program from https://cli.github.com and start this again."
	elif gh auth status >/dev/null 2>&1; then
		gh auth setup-git && get_animations || echo "Could not get the animations."
	else
		echo "Sign in to GitHub once, to get the animations."
		gh auth login --hostname github.com --git-protocol https --web && gh auth setup-git && get_animations || echo "Could not get the animations."
	fi
}

# All of it is read before it starts, because updating can replace this file.
main() {
	update_game
	local app="$PWD/.tools/Godot.app"
	if [ ! -d "$app" ]; then
		echo "Godot 4.8 is missing. It should be at: $app"
		exit 1
	fi
	echo "Starting AHA Hockey 26..."
	# Picks up new pictures, models and sounds after an update.
	"$app/Contents/MacOS/Godot" --headless --path "$PWD" --import --quiet >/dev/null 2>&1
	exec "$app/Contents/MacOS/Godot" --path "$PWD"
}

main; exit
