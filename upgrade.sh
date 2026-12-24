#!/bin/bash
#
# Upgrade Script for dotfilesv2
# Updates Homebrew packages, git submodules, and dotfiles repo
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

print_header() {
  echo ""
  echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}"
  echo -e "${BLUE}  $1${NC}"
  echo -e "${BLUE}══════════════════════════════════════════════════════════════${NC}"
}

print_step() { echo -e "${CYAN}→${NC} $1"; }
print_success() { echo -e "${GREEN}✓${NC} $1"; }
print_warning() { echo -e "${YELLOW}!${NC} $1"; }
print_error() { echo -e "${RED}✗${NC} $1"; }

confirm() {
  local prompt="$1"
  local default="${2:-y}"
  if [[ "$default" == "y" ]]; then
    read -p "$prompt [Y/n] " response
    response="${response:-y}"
  else
    read -p "$prompt [y/N] " response
    response="${response:-n}"
  fi
  [[ "$response" =~ ^[Yy]$ ]]
}

# ─── Detect Dotfiles Location ──────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -f "$SCRIPT_DIR/home/.zshrc.sh" ]]; then
  DOTFILES_DIR="$SCRIPT_DIR"
elif [[ -n "$DOTFILES" ]]; then
  DOTFILES_DIR="$DOTFILES"
elif [[ -d "$HOME/dotfiles/dotfilesv2" ]]; then
  DOTFILES_DIR="$HOME/dotfiles/dotfilesv2"
elif [[ -d "$HOME/dotfilesv2" ]]; then
  DOTFILES_DIR="$HOME/dotfilesv2"
else
  echo -e "${RED}Error: Cannot find dotfiles directory${NC}"
  exit 1
fi

# ─── Welcome ───────────────────────────────────────────────────────────────
clear
print_header "Dotfiles Upgrade"

echo ""
echo "  This script will upgrade:"
echo "    • Homebrew packages (starship, zoxide, fzf, etc.)"
echo "    • Zsh plugins (syntax highlighting, autosuggestions)"
echo "    • Dotfiles repository (git pull)"
echo "    • Links for anything the repo has added, and the Claude Code hooks"
echo ""
echo "  Dotfiles location: $DOTFILES_DIR"
echo ""

if ! confirm "Ready to upgrade?"; then
  echo "Upgrade cancelled."
  exit 0
fi

# ─── Update Dotfiles Repo ──────────────────────────────────────────────────
print_header "Update Dotfiles Repository"

cd "$DOTFILES_DIR"

STASHED=false

# Check for uncommitted changes. Only tracked ones: a plain stash leaves
# untracked files alone, and they do not stop a pull.
if [[ -n "$(git status --porcelain --untracked-files=no 2>/dev/null)" ]]; then
  print_warning "You have uncommitted changes in dotfiles"
  echo ""
  git status --short --untracked-files=no
  echo ""
  if confirm "Stash changes and continue?" "n"; then
    # "stash push" exits 0 even when it saves nothing (e.g. only a submodule
    # moved), and popping then would restore someone's older stash.
    stash_before=$(git rev-parse -q --verify refs/stash || true)
    git stash push -m "Auto-stash before upgrade $(date +%Y%m%d_%H%M%S)"
    if [[ "$(git rev-parse -q --verify refs/stash || true)" != "$stash_before" ]]; then
      print_success "Changes stashed"
      STASHED=true
    fi
  else
    print_warning "Skipping repo update"
    SKIP_REPO=true
  fi
fi

if [[ "$SKIP_REPO" != true ]]; then
  print_step "Pulling latest changes..."
  if git pull --rebase; then
    print_success "Dotfiles updated"
  else
    print_error "Failed to update dotfiles"
    if [[ "$STASHED" == true ]]; then
      git stash pop
      STASHED=false
    fi
  fi
fi

# ─── Link What the Repo Added ──────────────────────────────────────────────
# A file or folder added to the repo since this machine was set up has no link
# yet, so pulling it changes nothing here. Linking again is safe to repeat: a
# link that is already right is left alone, and a real file, or a link the
# person made to somewhere else, is asked about and moved aside, never deleted.
print_header "Link New Dotfiles"

if confirm "Link anything the repo has added since setup?"; then
  if "$DOTFILES_DIR/etc/symlink_dotfiles.sh"; then
    print_success "Links are up to date"
  else
    print_warning "Linking stopped early; run etc/symlink_dotfiles.sh to see why"
  fi
fi

# ─── Update Git Submodules ─────────────────────────────────────────────────
print_header "Update Zsh Plugins (Git Submodules)"

echo "  Plugins:"
echo "    • zsh-syntax-highlighting"
echo "    • zsh-autosuggestions"
echo "    • zsh-completions"
echo ""

if confirm "Sync plugins to the versions this repo pins?"; then
  print_step "Verifying submodule URLs..."

  # Verify submodule URLs match expected sources (security check)
  expected_urls=(
    "https://github.com/zsh-users/zsh-syntax-highlighting"
    "https://github.com/zsh-users/zsh-autosuggestions"
    "https://github.com/zsh-users/zsh-completions"
  )

  if [[ -f ".gitmodules" ]]; then
    for expected_url in "${expected_urls[@]}"; do
      if ! grep -q "$expected_url" .gitmodules; then
        print_error "Security: Unexpected submodule URL detected in .gitmodules"
        print_error "Expected URLs: ${expected_urls[*]}"
        echo ""
        echo "Current .gitmodules content:"
        cat .gitmodules
        exit 1
      fi
    done
    print_success "Submodule URLs verified"
  fi

  print_step "Updating submodules..."
  git submodule update --init --recursive
  print_success "Plugins match the pinned versions"

  # Defaults to No: this code is sourced by every new shell.
  echo ""
  echo "  You can also move the plugins to the newest upstream versions. That pulls"
  echo "  new, unreviewed add-on code which then runs in every shell."
  echo ""
  if confirm "Pull the newest plugin code?" "n"; then
    git submodule update --remote --merge
    print_success "Plugins moved to newest"
  fi
fi

# ─── Update Homebrew ───────────────────────────────────────────────────────
print_header "Update Homebrew Packages"

if ! command -v brew &>/dev/null; then
  print_warning "Homebrew not installed, skipping package updates"
else
  # List of packages we manage
  PACKAGES=(
    "starship"
    "zoxide"
    "fzf"
    "eza"
    "bat"
    "ripgrep"
    "fd"
    "git"
    "git-delta"
    "gh"
    "neovim"
    "lazygit"
    "tree-sitter-cli"
    "jq"
    "fnm"
  )

  print_step "Updating Homebrew..."
  brew update

  echo ""
  echo "  Checking for outdated packages..."
  echo ""

  # A package added to the list after this machine was set up is not outdated,
  # only absent, so the upgrade below would never bring it in.
  INSTALLED=$(brew list --formula -1 2>/dev/null || echo "")
  MISSING=()
  for pkg in "${PACKAGES[@]}"; do
    if ! echo "$INSTALLED" | grep -q "^$pkg\$"; then
      MISSING+=("$pkg")
    fi
  done

  if [[ ${#MISSING[@]} -gt 0 ]]; then
    echo "  Not installed on this machine yet: ${MISSING[*]}"
    echo ""
    if confirm "Install them?"; then
      for pkg in "${MISSING[@]}"; do
        print_step "Installing $pkg..."
        brew install "$pkg" || print_warning "Failed to install $pkg (continuing...)"
      done
    fi
    echo ""
  fi

  # Get list of outdated packages
  OUTDATED=$(brew outdated --formula 2>/dev/null || echo "")

  # Check which of our packages are outdated
  UPGRADES=()
  for pkg in "${PACKAGES[@]}"; do
    if echo "$OUTDATED" | grep -q "^$pkg\$"; then
      UPGRADES+=("$pkg")
    fi
  done

  if [[ ${#UPGRADES[@]} -eq 0 ]]; then
    print_success "All packages are up to date!"
  else
    echo "  The following packages have updates available:"
    echo ""
    for pkg in "${UPGRADES[@]}"; do
      current=$(brew list --versions "$pkg" 2>/dev/null | awk '{print $2}')
      latest=$(brew info "$pkg" 2>/dev/null | head -1 | awk '{print $3}')
      echo -e "    ${YELLOW}$pkg${NC}: $current → $latest"
    done
    echo ""

    if confirm "Upgrade these packages?"; then
      for pkg in "${UPGRADES[@]}"; do
        print_step "Upgrading $pkg..."
        brew upgrade "$pkg" 2>/dev/null || true
      done
      print_success "Packages upgraded"
    fi
  fi

  # Cleanup
  echo ""
  if confirm "Run brew cleanup to remove old versions?"; then
    print_step "Cleaning up..."
    brew cleanup
    print_success "Cleanup complete"
  fi
fi

# ─── Claude Code ───────────────────────────────────────────────────────────
# After Homebrew: the step needs jq. It asks before changing anything, and
# says so when there is nothing to do.
print_header "Claude Code: Folder View Follows the Agent"

"$DOTFILES_DIR/etc/claude_hooks.sh" || print_warning "Skipped the Claude Code step"

# ─── Pop Stashed Changes ───────────────────────────────────────────────────
if [[ "$STASHED" == true ]]; then
  print_header "Restore Stashed Changes"
  if confirm "Restore your stashed changes?"; then
    git stash pop
    print_success "Changes restored"
  else
    print_warning "Changes remain stashed. Run 'git stash pop' to restore."
  fi
fi

# ─── Summary ───────────────────────────────────────────────────────────────
print_header "Upgrade Complete!"

echo ""
echo -e "  ${GREEN}All components have been upgraded.${NC}"
echo ""
echo -e "  ${CYAN}What was updated:${NC}"
echo "    • Dotfiles repository"
echo "    • Zsh plugins (submodules)"
echo "    • Homebrew packages"
echo ""
echo -e "  ${CYAN}To apply changes:${NC}"
echo -e "    ${YELLOW}exec zsh${NC}  (restart shell)"
echo ""
echo -e "  ${CYAN}To check versions:${NC}"
echo -e "    ${YELLOW}starship --version${NC}"
echo -e "    ${YELLOW}zoxide --version${NC}"
echo -e "    ${YELLOW}fzf --version${NC}"
echo ""
