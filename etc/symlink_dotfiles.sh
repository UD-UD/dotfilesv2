#!/bin/bash
#
# Creates symlinks from dotfiles repo to home directory
#

set -e

# Link the clone this script belongs to, so a second clone never links the first.
# The fixed locations are only for a copy of the script run from somewhere else.
dotfiles="$(dirname "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)")"
if [[ ! -d "$dotfiles/home" ]]; then
  if [[ -d "$HOME/dotfiles/dotfilesv2" ]]; then
    dotfiles="$HOME/dotfiles/dotfilesv2"
  elif [[ -d "$HOME/dotfilesv2" ]]; then
    dotfiles="$HOME/dotfilesv2"
  fi
fi

# Where replaced files go; created only if something real is actually replaced.
BACKUP_DIR="${BACKUP_DIR:-$HOME/dotfiles_backup_$(date +%Y%m%d_%H%M%S)}"

echo ""
if [[ -d "$dotfiles/home" ]]; then
  echo "Symlinking dotfiles from $dotfiles"
else
  echo "Error: Cannot find dotfiles directory"
  echo "Checked: script directory, ~/dotfiles/dotfilesv2 and ~/dotfilesv2"
  exit 1
fi

link() {
  local from="$1"
  local to="$2"

  # Already the repo's own copy: linked here, or reached through a linked
  # parent folder. Left alone, so running this again changes nothing.
  if [[ -e "$to" ]] && [[ "$to" -ef "$from" ]]; then
    echo "  Already linked: $to"
    return
  fi

  # Something of the person's own is in the way: a real file or directory, or
  # a link they made to somewhere else (their own config, another dotfiles
  # repo). It is asked about and moved aside, never removed. Only a link that
  # points nowhere, or into this repo, is replaced without asking.
  local old_target=""
  [[ -L "$to" ]] && old_target="$(readlink "$to")"
  if [[ -e "$to" ]] && [[ "$old_target" != "$dotfiles"/* ]]; then
    local kind="real file"
    [[ -d "$to" ]] && kind="real directory"
    [[ -n "$old_target" ]] && kind="link to $old_target"
    local saved="$BACKUP_DIR/HOME/${to#"$HOME"/}"

    echo ""
    echo "  Warning: '$to' exists and is not a link into these dotfiles."
    echo "  This is a $kind; it will be moved to: $saved"
    read -p "  Replace with symlink? [y/N] " confirm || confirm=n # no answer is a no
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
      echo "  Skipping: $to"
      return
    fi
    if [[ -e "$saved" ]] || [[ -L "$saved" ]]; then
      echo "  Skipping: $to (a saved copy is already at $saved)"
      return
    fi

    mkdir -p "$(dirname "$saved")"
    # Lets revert.sh know which clone the links point into
    echo "$dotfiles" > "$BACKUP_DIR/.dotfiles_path"
    mv "$to" "$saved"
    echo "  Saved: $to -> $saved"
  fi

  echo "  Linking: $to -> $from"

  # Create parent directory if needed
  mkdir -p "$(dirname "$to")"

  # Remove an old link
  rm -f "$to"

  # Create symlink
  ln -s "$from" "$to"
}

echo ""
echo "=== Linking shell dotfiles ==="

# Link shell dotfiles (strip .sh extension)
for location in "$dotfiles"/home/.*; do
  [[ -f "$location" ]] || continue  # Skip if not a file

  file="$(basename "$location")"

  # Skip . and ..
  [[ "$file" == "." || "$file" == ".." ]] && continue

  # Strip .sh extension for the target
  target="${file%.sh}"

  link "$location" "$HOME/$target"
done

echo ""
echo "=== Linking config directories ==="

# Link .config subdirectories/files
if [[ -d "$dotfiles/home/.config" ]]; then
  mkdir -p "$HOME/.config"

  for item in "$dotfiles/home/.config"/*; do
    [[ -e "$item" ]] || continue
    name="$(basename "$item")"
    link "$item" "$HOME/.config/$name"
  done
fi

echo ""
echo "=== Linking git hooks ==="

# Link git hooks directory for core.hooksPath
link "$dotfiles/git/hooks" "$HOME/.git-hooks"

echo ""
echo "=== Linking Claude Code files ==="

# Link individual Claude Code files (the ~/.claude dir itself stays untracked —
# it holds machine-specific state; only portable files are symlinked in).
link "$dotfiles/claude/statusline-command.sh" "$HOME/.claude/statusline-command.sh"
link "$dotfiles/claude/follow-agent.sh" "$HOME/.claude/follow-agent.sh"
link "$dotfiles/claude/amp-window.sh" "$HOME/.claude/amp-window.sh"

echo ""
echo "=== Linking VS Code settings ==="

# Link the user/global VS Code settings (macOS path under Library, NOT ~/.config).
# This is distinct from the repo's own workspace-level .vscode/ folder. VS Code
# writes through the symlink, so settings changed via the UI flow back into the repo.
link "$dotfiles/vscode/settings.json" "$HOME/Library/Application Support/Code/User/settings.json"

echo ""
echo "=== Linking Obsidian themes ==="

# Obsidian themes live per-vault under <vault>/.obsidian/themes/. There's no
# single global path, so we read the vault list straight from Obsidian's own
# config (obsidian.json) and link each theme into every vault. Dependency-free
# parse: vault "path" values are quoted and never contain embedded quotes.
obsidian_config="$HOME/Library/Application Support/obsidian/obsidian.json"
if [[ -f "$obsidian_config" ]] && [[ -d "$dotfiles/obsidian/themes" ]]; then
  grep -o '"path":"[^"]*"' "$obsidian_config" \
    | sed 's/^"path":"//; s/"$//' \
    | while IFS= read -r vault; do
        [[ -d "$vault" ]] || continue
        for theme in "$dotfiles/obsidian/themes"/*/; do
          [[ -d "$theme" ]] || continue
          theme_name="$(basename "$theme")"
          link "${theme%/}" "$vault/.obsidian/themes/$theme_name"
        done
      done
else
  echo "  Skipping: no obsidian.json or no repo themes found"
fi

echo ""
echo "=== Symlinks created successfully ==="
echo ""
echo "Restart your terminal or run: exec zsh"
