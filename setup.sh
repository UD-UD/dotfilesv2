#!/bin/bash
#
# Remote Installer for dotfilesv2
# Usage: curl -fsSL https://raw.githubusercontent.com/UD-UD/dotfilesv2/master/setup.sh | bash
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Under `curl … | bash` stdin is this script itself, so any prompt would take the
# script's own lines as answers. Everything that asks a question runs through here.
with_terminal() {
  if [[ -t 0 ]]; then
    "$@"
  elif { : </dev/tty; } 2>/dev/null; then
    "$@" </dev/tty
  else
    echo -e "${RED}✗ No terminal to ask questions on${NC}"
    echo ""
    echo "  Clone the repository (if it is not there yet) and run the setup yourself:"
    echo "    git clone https://github.com/UD-UD/dotfilesv2.git $DOTFILES_DIR"
    echo "    cd $DOTFILES_DIR && ./bootstrap.sh"
    exit 1
  fi
}

echo ""
echo -e "${BLUE}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║              dotfilesv2 - Remote Installer                   ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""

# ─── Check Requirements ────────────────────────────────────────────────────
echo -e "${CYAN}Checking requirements...${NC}"

if ! command -v git &>/dev/null; then
  echo -e "${RED}✗ Git is not installed${NC}"
  echo ""
  echo "  Please install Git first:"
  echo "    • macOS: xcode-select --install"
  echo "    • or: brew install git"
  exit 1
fi
echo -e "${GREEN}✓${NC} Git is installed"

if [[ "${SHELL##*/}" != "zsh" ]]; then
  echo -e "${YELLOW}!${NC} Your default shell is ${SHELL##*/}, not zsh"
  echo "  Run: chsh -s /bin/zsh"
fi

# ─── Determine Install Location ────────────────────────────────────────────
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfilesv2}"

echo ""
echo -e "${CYAN}Installation directory:${NC} $DOTFILES_DIR"

if [[ -d "$DOTFILES_DIR" ]]; then
  echo -e "${YELLOW}!${NC} Directory already exists"
  echo ""
  with_terminal read -p "  Remove and reinstall? [y/N] " response
  if [[ "$response" =~ ^[Yy]$ ]]; then
    # Sanity check - ensure it's a reasonable path
    if [[ -z "$DOTFILES_DIR" ]] || [[ "$DOTFILES_DIR" == "/" ]] || [[ "$DOTFILES_DIR" == "$HOME" ]]; then
      echo -e "${RED}Error: Invalid removal path. Will not remove: $DOTFILES_DIR${NC}"
      exit 1
    fi
    echo -e "  ${CYAN}→${NC} Removing existing directory..."
    rm -rf "$DOTFILES_DIR"
  else
    echo ""
    echo "  To update instead, run:"
    echo -e "    ${YELLOW}cd $DOTFILES_DIR && git pull${NC}"
    echo ""
    echo "  Or set a different location:"
    echo -e "    ${YELLOW}curl -fsSL ... | DOTFILES_DIR=~/my-dotfiles bash${NC}"
    exit 0
  fi
fi

# ─── Clone Repository ──────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}Cloning repository...${NC}"
git clone --branch master https://github.com/UD-UD/dotfilesv2.git "$DOTFILES_DIR"
echo -e "${GREEN}✓${NC} Repository cloned"

# ─── Run Bootstrap ─────────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}Running bootstrap...${NC}"
echo ""

cd "$DOTFILES_DIR"
with_terminal ./bootstrap.sh

echo ""
echo -e "${GREEN}Installation complete!${NC}"
echo ""
echo "  Restart your terminal or run:"
echo -e "    ${YELLOW}exec zsh${NC}"
echo ""
