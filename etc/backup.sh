#!/bin/bash
# Creates timestamped backup of all config files before modernization

set -e

BACKUP_DIR="$HOME/dotfiles_backup_$(date +%Y%m%d_%H%M%S)"
# The clone this script belongs to, unless told otherwise
DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

echo "Creating backup at: $BACKUP_DIR"
if ! mkdir -p "$BACKUP_DIR/HOME"; then
  echo "Error: Failed to create backup directory: $BACKUP_DIR"
  echo "Check disk space and permissions."
  exit 1
fi

# Backup dotfiles repo files. Under repo/, because on macOS's case-insensitive
# disk a copy of home/ beside HOME/ would be the same folder.
echo "Backing up dotfiles repo..."
mkdir -p "$BACKUP_DIR/repo"
cp -r "$DOTFILES_DIR/home" "$BACKUP_DIR/repo/" 2>/dev/null || true
cp -r "$DOTFILES_DIR/terminal" "$BACKUP_DIR/repo/" 2>/dev/null || true
cp -r "$DOTFILES_DIR/install" "$BACKUP_DIR/repo/" 2>/dev/null || true
cp -r "$DOTFILES_DIR/etc" "$BACKUP_DIR/repo/" 2>/dev/null || true
cp "$DOTFILES_DIR/bootstrap.sh" "$BACKUP_DIR/repo/" 2>/dev/null || true

# Saved under HOME/<path from $HOME>, the layout revert.sh reads. Links are
# followed so the backup holds real content.
save() {
  local path="$1"
  [[ -e "$HOME/$path" ]] || return 0
  mkdir -p "$(dirname "$BACKUP_DIR/HOME/$path")"
  if ! cp -RLp "$HOME/$path" "$BACKUP_DIR/HOME/$path"; then
    echo "  Warning: could not fully back up: $HOME/$path"
  fi
}

# Everything symlink_dotfiles.sh can replace: revert.sh removes any link into the
# repo that the backup holds no file for.
echo "Backing up home directory dotfiles..."
for location in "$DOTFILES_DIR"/home/.*; do
  [[ -f "$location" ]] || continue
  name="$(basename "$location")"
  save "${name%.sh}"
done
for item in "$DOTFILES_DIR"/home/.config/*; do
  [[ -e "$item" ]] || continue
  save ".config/$(basename "$item")"
done
save ".zprofile"
save ".git-hooks"
save ".claude/statusline-command.sh"
save "Library/Application Support/Code/User/settings.json"

# Store the dotfiles directory path for revert
echo "$DOTFILES_DIR" > "$BACKUP_DIR/.dotfiles_path"

echo ""
echo "Backup complete!"
echo "Location: $BACKUP_DIR"
echo ""
echo "To revert later, run:"
echo "  $DOTFILES_DIR/etc/revert.sh $BACKUP_DIR"
