#!/bin/bash
set -euo pipefail
# No data purge; only move the installed bundle to Trash. The user can restore it.
dest_dir="${DOTBUBBLE_INSTALL_DIR:-$HOME/Applications}"
trash="${DOTBUBBLE_TRASH_DIR:-$HOME/.Trash}"
dest="$dest_dir/DotBubble.app"
if [[ ! -d "$dest" ]]; then echo "DotBubble is not installed at $dest"; exit 0; fi
echo "Disable the optional login item in DotBubble settings before uninstalling."
if [[ "${1:-}" != "--yes" ]]; then
  printf "Move the application to Trash? [y/N] "
  read -r answer; [[ "$answer" == y || "$answer" == Y ]] || exit 0
fi
while IFS= read -r pid; do [[ -n "$pid" ]] && kill -TERM "$pid" 2>/dev/null || true; done < <(pgrep -f "^$dest/Contents/MacOS/DotBubble( |$)" || true)
mkdir -p "$trash"
mv "$dest" "$trash/DotBubble-$(date +%Y%m%d-%H%M%S)-$$.app"
echo "Application moved to Trash. Private reminders and preferences are untouched."
