#!/bin/bash
#
# Bootstrap Script for Dotfiles
# Interactive setup for a new Mac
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

# ─── Welcome ────────────────────────────────────────────────────────────────
clear
print_header "Dotfiles Bootstrap"

echo ""
echo "  Welcome to the dotfiles setup!"
echo ""
echo "  This script will:"
echo "    1. Check your shell (zsh required)"
echo "    2. Backup existing dotfiles"
echo "    3. Clone or update the dotfiles repository"
echo "    4. Initialize git submodules (zsh plugins)"
echo "    5. Create symlinks"
echo "    6. Install packages (optional)"
echo ""

if ! confirm "Ready to begin?"; then
  echo "Setup cancelled."
  exit 0
fi

# ─── Shell Check ────────────────────────────────────────────────────────────
print_header "Shell Check"

CURRENT_SHELL="${SHELL##*/}"
if [[ "$CURRENT_SHELL" != "zsh" ]]; then
  print_warning "Your default shell is: $CURRENT_SHELL"
  echo ""
  echo "  This setup requires zsh. macOS comes with zsh pre-installed."
  echo ""
  echo "  To change your default shell, run:"
  echo -e "    ${YELLOW}chsh -s /bin/zsh${NC}"
  echo ""
  if ! confirm "Continue anyway?"; then
    exit 0
  fi
else
  print_success "Shell is zsh"
fi

# ─── Setup Paths ────────────────────────────────────────────────────────────
print_header "Setup Location"

# Auto-detect if running from within the repo
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -f "$SCRIPT_DIR/home/.zshrc.sh" ]]; then
  DOTFILES_DIR="$SCRIPT_DIR"
  print_success "Running from dotfiles directory: $DOTFILES_DIR"
  CLONE_NEEDED=false
else
  # Default installation paths
  DEV_DIR="$HOME/dotfiles"
  DOTFILES_DIR="$DEV_DIR/dotfilesv2"
  CLONE_NEEDED=true

  echo "  Dotfiles will be installed to: $DOTFILES_DIR"
  echo ""

  if [[ -d "$DOTFILES_DIR" ]]; then
    print_warning "Directory already exists: $DOTFILES_DIR"
    if confirm "Update existing installation?"; then
      CLONE_NEEDED=false
    else
      echo "Please remove or rename the existing directory and try again."
      exit 1
    fi
  fi
fi

# ─── Extract Custom Configurations ─────────────────────────────────────────
print_header "Extract Custom Configurations"

echo "  Before installing the opinionated dotfiles, let's extract your"
echo "  current custom configurations (aliases, exports, functions) for review."
echo ""
echo "  System-level tools (Homebrew, etc.) will be auto-detected - no action needed."
echo ""

if confirm "Extract custom configurations for review?"; then
  if [[ -f "$DOTFILES_DIR/etc/migrate_custom_configs.sh" ]]; then
    "$DOTFILES_DIR/etc/migrate_custom_configs.sh"
  else
    print_warning "Migration script not found, skipping extraction"
  fi
else
  print_warning "Skipped custom configuration extraction"
  echo ""
  echo "  Note: You can run it manually later with:"
  echo -e "    ${YELLOW}$DOTFILES_DIR/etc/migrate_custom_configs.sh${NC}"
fi

# ─── Backup ─────────────────────────────────────────────────────────────────
print_header "Backup Existing Dotfiles"

# The symlink step moves whatever it replaces in here, so there is one list of
# what gets saved: the list of what gets linked.
export BACKUP_DIR="$HOME/dotfiles_backup_$(date +%Y%m%d_%H%M%S)"

echo "  Any real file or folder that a symlink would replace is asked about first,"
echo "  then moved to: $BACKUP_DIR"

# ─── Clone Repository ───────────────────────────────────────────────────────
if [[ "$CLONE_NEEDED" == true ]]; then
  print_header "Clone Repository"

  mkdir -p "$DEV_DIR"
  cd "$DEV_DIR"

  if confirm "Clone dotfiles repository?"; then
    print_step "Cloning repository..."
    git clone https://github.com/UD-UD/dotfilesv2.git
    print_success "Repository cloned"
  else
    print_error "Repository is required. Exiting."
    exit 1
  fi
fi

cd "$DOTFILES_DIR"

# ─── Git Submodules ─────────────────────────────────────────────────────────
print_header "Git Submodules (Zsh Plugins)"

echo "  The following plugins will be initialized:"
echo "    • zsh-syntax-highlighting"
echo "    • zsh-autosuggestions"
echo "    • zsh-completions"
echo ""

if confirm "Initialize git submodules?"; then
  print_step "Verifying submodule URLs..."

  # Verify submodule URLs match expected sources (security check)
  expected_urls=(
    "https://github.com/zsh-users/zsh-syntax-highlighting.git"
    "https://github.com/zsh-users/zsh-autosuggestions"
    "https://github.com/zsh-users/zsh-completions.git"
  )

  if [[ -f ".gitmodules" ]]; then
    # The whole list must match: a fourth submodule or a look-alike URL fails
    actual_list="$(git config --file .gitmodules --get-regexp '\.url$' | cut -d' ' -f2- | LC_ALL=C sort)"
    expected_list="$(printf '%s\n' "${expected_urls[@]}" | LC_ALL=C sort)"
    if [[ "$actual_list" != "$expected_list" ]]; then
      print_error "Security: Unexpected submodule URL detected in .gitmodules"
      print_error "Expected URLs: ${expected_urls[*]}"
      echo ""
      echo "Current .gitmodules content:"
      cat .gitmodules
      exit 1
    fi
    print_success "Submodule URLs verified"
  fi

  print_step "Initializing submodules..."
  git submodule update --init --recursive
  print_success "Submodules initialized"
fi

# ─── Git Configuration ─────────────────────────────────────────────────────
print_header "Git Configuration"

GITCONFIG_FILE="$DOTFILES_DIR/home/.gitconfig"
GITCONFIG_TEMPLATE="$DOTFILES_DIR/home/.gitconfig.template"
IDENTITIES_FILE="$HOME/.git-identities"

if [[ -f "$GITCONFIG_FILE" ]]; then
  print_success "Git config already exists at: $GITCONFIG_FILE"
  if confirm "Reconfigure git user info?" "n"; then
    CONFIGURE_GIT=true
  else
    CONFIGURE_GIT=false
  fi
else
  echo "  Let's set up your git identity."
  echo ""
  CONFIGURE_GIT=true
fi

if [[ "$CONFIGURE_GIT" == true ]]; then
  echo ""

  # Ask if user has multiple identities
  if confirm "Do you have multiple GitHub identities (work, personal, etc.)?" "n"; then
    # Multiple identities flow
    echo ""
    print_step "Setting up multiple git identities..."
    echo ""

    # Create identities file with header
    cat > "$IDENTITIES_FILE" << 'EOF'
# Git Identities - Auto-generated by bootstrap.sh
# Format: ALIAS|Name|Email
# Example: PERSONAL|John Doe|john@personal.com
EOF

    # Set secure permissions
    chmod 600 "$IDENTITIES_FILE"

    # Array to store identities for later use
    declare -a identities_list

    # Loop to collect identities
    while true; do
      echo ""
      read -p "  Identity alias (e.g., 'personal', 'work'): " id_alias
      read -p "  Your name for this identity: " id_name
      read -p "  Your email for this identity: " id_email

      # Append to identities file
      echo "$id_alias|$id_name|$id_email" >> "$IDENTITIES_FILE"
      identities_list+=("$id_alias|$id_name|$id_email")

      print_success "Identity '$id_alias' added"
      echo ""

      # Ask if they want to add more
      if ! confirm "Add another identity?" "n"; then
        break
      fi
    done

    echo ""
    print_success "Git identities configured: $IDENTITIES_FILE"
    echo ""
    echo "  Configured identities:"
    for id in "${identities_list[@]}"; do
      IFS='|' read -r alias name email <<< "$id"
      echo "    • $alias - $name <$email>"
    done
    echo ""

    # Use first identity for global .gitconfig
    IFS='|' read -r GIT_ALIAS GIT_NAME GIT_EMAIL <<< "${identities_list[0]}"
    print_step "Using '$GIT_ALIAS' as default global identity"

    # Ask for GitHub username (same for all identities)
    read -p "  Your GitHub username: " GIT_USER
    echo ""

  else
    # Single identity flow (original behavior)
    echo ""
    read -p "  Your name (for git commits): " GIT_NAME
    read -p "  Your email (for git commits): " GIT_EMAIL
    read -p "  Your GitHub username: " GIT_USER
    echo ""
  fi

  # An existing config holds things added since (credential helpers and the
  # like), so it is only ever edited in place. The template is for a new one.
  GITCONFIG_NEW=false
  if [[ ! -f "$GITCONFIG_FILE" ]]; then
    if [[ -f "$GITCONFIG_TEMPLATE" ]]; then
      print_step "Creating git config from template..."
      cp "$GITCONFIG_TEMPLATE" "$GITCONFIG_FILE"
      GITCONFIG_NEW=true
    else
      print_error "Template not found: $GITCONFIG_TEMPLATE"
    fi
  fi

  if [[ -f "$GITCONFIG_FILE" ]]; then
    # git config, not text substitution, so any character in a name is safe.
    # A new file takes every answer, to clear the template's placeholders;
    # an existing one keeps its value where the answer was left empty.
    set_git_value() {
      if [[ -n "$2" || "$GITCONFIG_NEW" == true ]]; then
        git config --file "$GITCONFIG_FILE" "$1" "$2"
      fi
    }
    set_git_value user.name "$GIT_NAME"
    set_git_value user.email "$GIT_EMAIL"
    set_git_value github.user "$GIT_USER"
    print_success "Git config saved with your info"
  fi
fi

# ─── Symlinks ───────────────────────────────────────────────────────────────
print_header "Create Symlinks"

echo "  The following symlinks will be created:"
echo "    • ~/.zshrc -> dotfiles/home/.zshrc.sh"
echo "    • ~/.zshenv -> dotfiles/home/.zshenv.sh"
echo "    • ~/.zlogin -> dotfiles/home/.zlogin.sh"
echo "    • ~/.gitconfig -> dotfiles/home/.gitconfig"
echo "    • ~/.config/starship.toml -> dotfiles/home/.config/starship.toml"
echo ""

if confirm "Create symlinks?"; then
  "$DOTFILES_DIR/etc/symlink_dotfiles.sh"
  print_success "Symlinks created"
fi

# ─── Install Packages ───────────────────────────────────────────────────────
print_header "Install Packages"

echo "  The install script will install:"
echo "    • starship (prompt)"
echo "    • zoxide (smart cd)"
echo "    • fzf (fuzzy finder)"
echo "    • eza, bat, ripgrep, fd (modern CLI tools)"
echo "    • git, gh, neovim, fnm, python3, gnupg"
echo ""

if confirm "Run the install script now?"; then
  "$DOTFILES_DIR/install/install.sh"
else
  print_warning "Skipped package installation"
  echo ""
  echo "  You can run it later with:"
  echo -e "    ${YELLOW}$DOTFILES_DIR/install/install.sh${NC}"
fi

# ─── Claude Code ────────────────────────────────────────────────────────────
# After the packages: the step needs jq. It asks before changing anything and
# says so when Claude Code is not installed.
print_header "Claude Code: Folder View Follows the Agent (Optional)"

"$DOTFILES_DIR/etc/claude_hooks.sh" || print_warning "Skipped the Claude Code step"

# ─── GPG Setup ──────────────────────────────────────────────────────────────
print_header "GPG Configuration (Optional)"

echo "  GPG allows you to sign your git commits for verification."
echo ""

if confirm "Configure GPG for signed commits?" "n"; then
  echo ""
  echo "  To enable signed commits, you'll need to:"
  echo ""
  echo "  1. Generate a GPG key (if you don't have one):"
  echo -e "     ${YELLOW}gpg --full-generate-key${NC}"
  echo ""
  echo "  2. List your keys to find your key ID:"
  echo -e "     ${YELLOW}gpg --list-secret-keys --keyid-format=long${NC}"
  echo ""
  echo "  3. Configure git to use your key:"
  echo -e "     ${YELLOW}git config --global user.signingkey YOUR_KEY_ID${NC}"
  echo -e "     ${YELLOW}git config --global commit.gpgsign true${NC}"
  echo ""
fi

# ─── Complete ───────────────────────────────────────────────────────────────
print_header "Setup Complete!"

echo ""
echo -e "  ${GREEN}Your dotfiles are now configured!${NC}"
echo ""
echo -e "  ${CYAN}Next steps:${NC}"
echo -e "    1. Restart your terminal or run: ${YELLOW}exec zsh${NC}"
echo -e "    2. If you installed fnm, run: ${YELLOW}fnm install --lts${NC}"
echo ""
echo -e "  ${CYAN}Useful commands:${NC}"
echo -e "    • ${YELLOW}z <path>${NC}   - Smart directory jump (after visiting once)"
echo -e "    • ${YELLOW}Ctrl+R${NC}     - Fuzzy search command history"
echo -e "    • ${YELLOW}gs${NC}         - Git status"
echo -e "    • ${YELLOW}ll${NC}         - List files"
echo ""
# The folder only exists if something was actually replaced
if [[ -d "$BACKUP_DIR" ]]; then
  echo -e "  ${CYAN}To revert changes:${NC}"
  echo -e "    ${YELLOW}$DOTFILES_DIR/etc/revert.sh $BACKUP_DIR${NC}"
  echo ""
fi
