#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest_dir="${DOTBUBBLE_INSTALL_DIR:-$HOME/Applications}"
built=.build/DotBubble.app
if [[ ! -d "$built" ]]; then ./scripts/build.sh; fi
codesign --verify "$built"
mkdir -p "$dest_dir"
dest="$dest_dir/DotBubble.app"
stage=$(mktemp -d "$dest_dir/.dotbubble-install.XXXXXX")
trap 'if [[ -d "$stage/Previous.app" && ! -d "$dest" ]]; then mv "$stage/Previous.app" "$dest"; fi; rm -rf "$stage"' EXIT
ditto "$built" "$stage/DotBubble.app"
codesign --verify "$stage/DotBubble.app"
if [[ "${1:-}" != "--no-launch" ]]; then
  # The old executable alone may be stopped; do not touch unrelated apps or user data.
  while IFS= read -r pid; do [[ -n "$pid" ]] && kill -TERM "$pid" 2>/dev/null || true; done < <(pgrep -f "^$dest/Contents/MacOS/DotBubble( |$)" || true)
fi
if [[ -d "$dest" ]]; then mv "$dest" "$stage/Previous.app"; fi
mv "$stage/DotBubble.app" "$dest"
if [[ -d "$stage/Previous.app" ]]; then
  backup_dir="$dest_dir/.DotBubble-backups"
  mkdir -p "$backup_dir"
  mv "$stage/Previous.app" "$backup_dir/DotBubble-$(date +%Y%m%d-%H%M%S)-$$.app"
fi
if [[ "${1:-}" != "--no-launch" ]]; then open "$dest"; fi
echo "Installed $dest (local reminders preserved)"
