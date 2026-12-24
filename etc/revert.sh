#!/bin/bash
# Reverts the home folder to a previous backup. The repo itself is never
# touched: git is its history.

set -e

BACKUP_DIR="$1"

# Show usage if no argument
if [[ -z "$BACKUP_DIR" ]]; then
  echo "Usage: ./revert.sh <backup_directory>"
  echo ""
  echo "Available backups:"
  ls -dt ~/dotfiles_backup_* 2>/dev/null | head -10 || echo "  No backups found"
  exit 1
fi

# Validate backup directory
if [[ ! -d "$BACKUP_DIR" ]]; then
  echo "Error: Backup directory not found: $BACKUP_DIR"
  exit 1
fi

# Without this, a wrong folder would still remove every link below. The name is
# matched as it is stored: a Mac's disk ignores case, so a plain test would also
# accept the home/ folder of a backup made by the older backup.sh, which is a
# copy of the repo and not anyone's own files.
if [[ -z "$(find "$BACKUP_DIR/" -maxdepth 1 -type d -name HOME)" ]]; then
  if compgen -G "$BACKUP_DIR/home_*" >/dev/null; then
    echo "Error: $BACKUP_DIR was made by an older backup.sh, in a layout this script cannot restore."
    echo "Your own files are the home_* files in it. Put one back by hand, for example:"
    echo "  rm ~/.zshrc && cp \"$BACKUP_DIR/home_zshrc\" ~/.zshrc"
  else
    echo "Error: No HOME/ folder in $BACKUP_DIR - nothing to revert"
  fi
  exit 1
fi
BACKUP_DIR="$(cd "$BACKUP_DIR" && pwd)"

# Get the original dotfiles path
if [[ -f "$BACKUP_DIR/.dotfiles_path" ]]; then
  DOTFILES_DIR="$(cat "$BACKUP_DIR/.dotfiles_path")"
else
  DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
DOTFILES_DIR="${DOTFILES_DIR%/}"
# The same folder with every link resolved, to recognise it by either spelling
DOTFILES_REAL="$(cd "$DOTFILES_DIR" 2>/dev/null && pwd -P || echo "$DOTFILES_DIR")"

echo "Reverting from: $BACKUP_DIR"
echo "To dotfiles at: $DOTFILES_DIR"
echo ""
read -p "Are you sure you want to revert? (y/N) " confirm
if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
  echo "Cancelled."
  exit 0
fi

restored=0
unlinked=0

# Remove every link on the way from $HOME down to $HOME/$1, so that a copy can
# never write through one into the repo.
unlink_path() {
  local rest="$1"
  local current="$HOME"
  while [[ -n "$rest" ]]; do
    current="$current/${rest%%/*}"
    if [[ "$rest" == */* ]]; then
      rest="${rest#*/}"
    else
      rest=""
    fi
    if [[ -L "$current" ]]; then
      echo "  Removing link: $current -> $(readlink "$current")"
      rm "$current"
      unlinked=$((unlinked + 1))
    fi
  done
}

# True when the folder that would receive $1 is inside the repo
inside_repo() {
  local dir
  dir="$(dirname "$1")"
  while [[ ! -d "$dir" ]]; do dir="$(dirname "$dir")"; done
  dir="$(cd "$dir" && pwd -P)"
  [[ "$dir/" == "$DOTFILES_REAL/"* ]]
}

echo ""
echo "Restoring home directory files..."

while IFS= read -r -d '' saved; do
  path="${saved#"$BACKUP_DIR"/HOME/}"
  target="$HOME/$path"

  unlink_path "$path"

  if inside_repo "$target"; then
    echo "  Skipping (inside the dotfiles repo): $target"
  elif [[ -d "$saved" ]] && [[ ! -L "$saved" ]]; then
    if [[ ! -e "$target" ]]; then
      mkdir -p "$target"
      restored=$((restored + 1))
    fi
  elif [[ -d "$target" ]]; then
    echo "  Skipping (a directory is in the way): $target"
  else
    mkdir -p "$(dirname "$target")"
    cp -RPp "$saved" "$target"
    echo "  Restored: $target"
    restored=$((restored + 1))
  fi
done < <(find "$BACKUP_DIR/HOME" -mindepth 1 -print0)

# Links the backup had nothing for: these did not exist before. The folders are
# the ones symlink_dotfiles.sh links into.
for dir in "$HOME" "$HOME/.config" "$HOME/.claude" "$HOME/Library/Application Support/Code/User"; do
  for entry in "$dir"/.* "$dir"/*; do
    [[ -L "$entry" ]] || continue
    points_to="$(readlink "$entry")"
    if [[ "$points_to" == "$DOTFILES_DIR/"* ]] || [[ "$points_to" == "$DOTFILES_REAL/"* ]]; then
      echo "  Removing link: $entry -> $points_to"
      rm "$entry"
      unlinked=$((unlinked + 1))
    fi
  done
done

echo ""
if [[ $restored -eq 0 && $unlinked -eq 0 ]]; then
  echo "Nothing to revert: no files in the backup and no links into the repo."
  exit 0
fi
echo "Revert complete! Restored: $restored, links removed: $unlinked"
echo ""
echo "Restart your terminal or run: exec zsh"
