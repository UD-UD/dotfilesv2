#!/usr/bin/env zsh
#
# Zsh Configuration - Optimized for macOS (Apple Silicon)
# Target startup time: <100ms
#
# Profile startup: uncomment zmodload line below and zprof at bottom
# zmodload zsh/zprof

# ─── Safety Options ─────────────────────────────────────────────────────────
setopt NO_RM_STAR_SILENT      # Ask for confirmation on rm *
setopt INTERACTIVE_COMMENTS   # Allow comments in interactive shells

# ─── Early Local Overrides ─────────────────────────────────────────────────
# Load local config FIRST to allow custom Homebrew paths and other settings
# This ensures your custom configurations take precedence
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"

# ─── Early Secrets Loading ─────────────────────────────────────────────────
# Load secrets early for tools that need them during initialization
# Readable by group or others? Tighten it. The glob test spawns nothing.
() { (( $# )) && chmod 600 "$1" } "$HOME"/.secrets(N-A,N-R)
[[ -f "$HOME/.secrets" ]] && source "$HOME/.secrets"

# ─── Homebrew ───────────────────────────────────────────────────────────────
# Detect and initialize Homebrew (Apple Silicon, Intel, or custom location)
# IMPORTANT: Only initialize if brew is not already available
# This preserves custom Homebrew installations set in ~/.zshrc.local
if ! command -v brew &>/dev/null && [[ -z "$HOMEBREW_PREFIX" ]]; then
  # Try common Homebrew locations only if brew not found
  if [[ -f "/opt/homebrew/bin/brew" ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)" 2>/dev/null || true
  elif [[ -f "/usr/local/bin/brew" ]]; then
    eval "$(/usr/local/bin/brew shellenv)" 2>/dev/null || true
  elif [[ -f "$HOME/homebrew/bin/brew" ]]; then
    eval "$($HOME/homebrew/bin/brew shellenv)" 2>/dev/null || true
  fi
fi

# In a login shell, /etc/zprofile (path_helper) runs after .zshenv and moves the
# system folders ahead of Homebrew, and the block above then skips because brew
# is found. Put Homebrew back just before them; whatever is already in front
# (e.g. a Node version manager) stays in front.
if [[ -n "$HOMEBREW_PREFIX" ]]; then
  () {
    local brew_at=${path[(ie)$HOMEBREW_PREFIX/bin]}
    (( brew_at <= $#path && brew_at < ${path[(ie)/usr/bin]} )) && return
    local -a brew_dirs=("$HOMEBREW_PREFIX/bin" "$HOMEBREW_PREFIX/sbin")
    local at=${path[(i)(/usr/local/bin|/usr/bin)]}
    local -a before=("${(@)path[1,at-1]}") after=("${(@)path[at,-1]}")
    path=("${(@)before:|brew_dirs}" "${brew_dirs[@]}" "${(@)after:|brew_dirs}")
  }
fi

# ─── Dotfiles Path ──────────────────────────────────────────────────────────
# Auto-detect dotfiles location
if [[ -n "$DOTFILES" ]]; then
  : # Use existing DOTFILES env var
elif [[ -f "${${(%):-%x}:A:h:h}/terminal/start.sh" ]]; then
  # This file is <repo>/home/.zshrc.sh, reached through the ~/.zshrc symlink
  DOTFILES="${${(%):-%x}:A:h:h}"
elif [[ -d "$HOME/dotfiles/dotfilesv2" ]]; then
  DOTFILES="$HOME/dotfiles/dotfilesv2"
elif [[ -d "$HOME/dotfilesv2" ]]; then
  DOTFILES="$HOME/dotfilesv2"
else
  DOTFILES="$HOME/dotfiles/dotfilesv2"  # Fallback
fi
export DOTFILES

# ─── Core Configuration ─────────────────────────────────────────────────────
source "$DOTFILES/terminal/start.sh"

# ─── Completions ────────────────────────────────────────────────────────────
# Add zsh-completions to fpath before compinit
fpath=("$DOTFILES/terminal/zsh-completions/src" $fpath)
source "$DOTFILES/terminal/completion.sh"

# ─── Syntax Highlighting ────────────────────────────────────────────────────
# Must be sourced before zsh-autosuggestions for proper interaction
if [[ -f "$DOTFILES/terminal/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
  source "$DOTFILES/terminal/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi

# ─── Autosuggestions ────────────────────────────────────────────────────────
if [[ -f "$DOTFILES/terminal/zsh-autosuggestion/zsh-autosuggestions.zsh" ]]; then
  source "$DOTFILES/terminal/zsh-autosuggestion/zsh-autosuggestions.zsh"
  ZSH_AUTOSUGGEST_STRATEGY=(history completion)
  ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=20
fi

# ─── Git Aliases ────────────────────────────────────────────────────────────
source "$DOTFILES/terminal/git-alias.sh"

# ─── Ghostty (themes + font toggle) ─────────────────────────────────────────
source "$DOTFILES/terminal/ghostty.sh"

# ─── Fuzzy Finder (fzf) ─────────────────────────────────────────────────────
if command -v fzf &>/dev/null; then
  # fzf 0.48+ uses this method
  if [[ -f "$HOMEBREW_PREFIX/opt/fzf/shell/completion.zsh" ]]; then
    source "$HOMEBREW_PREFIX/opt/fzf/shell/completion.zsh"
    source "$HOMEBREW_PREFIX/opt/fzf/shell/key-bindings.zsh"
  else
    # Fallback for newer fzf versions
    source <(fzf --zsh 2>/dev/null) || true
  fi

  # fzf configuration - use fd for speed and to exclude sensitive directories
  FZF_EXCLUDES="--exclude .git --exclude .ssh --exclude .gnupg --exclude node_modules --exclude .env --exclude .secrets --exclude Library --exclude .cache"

  if command -v fd &>/dev/null; then
    export FZF_DEFAULT_COMMAND="fd --type f --hidden --follow $FZF_EXCLUDES"
    export FZF_CTRL_T_COMMAND="fd --type f --hidden --follow $FZF_EXCLUDES"
    export FZF_ALT_C_COMMAND="fd --type d --hidden --follow $FZF_EXCLUDES"
  fi

  export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border --info=inline'
  export FZF_CTRL_T_OPTS='--preview "bat --color=always --style=numbers --line-range=:500 {} 2>/dev/null || cat {}"'
  export FZF_ALT_C_OPTS='--preview "eza --tree --color=always {} 2>/dev/null || ls -la {}"'
fi

# ─── Node.js (nvm takes precedence, else fnm) ───────────────────────────────
# If ~/.zshrc.local set up nvm (it loads at the top of this file), that is the
# active version manager and fnm must stay out of the way - running both leaves
# two shims fighting over PATH. fnm's --use-on-cd hook also calls `fnm use` in
# any directory holding package.json/.nvmrc/.node-version, and fnm panics there
# if the shell's cwd has been deleted (upstream unwraps current_dir()), so an
# unused fnm is not merely redundant, it is a crash source.
if [[ -z "$NVM_DIR" ]] && command -v fnm &>/dev/null; then
  eval "$(fnm env --use-on-cd)" 2>/dev/null || true
fi

# ─── Starship Prompt ─────────────────────────────────────────────────────────
if command -v starship &>/dev/null; then
  eval "$(starship init zsh)" 2>/dev/null || true
fi

# ─── Smart Navigation (zoxide — must be near end of .zshrc) ─────────────────
# NOTE: Do NOT use --cmd cd here. It replaces the cd builtin with a zoxide
# function, which breaks non-interactive shells and AI agents that use cd
# without sourcing .zshrc (they get "__zoxide_z: command not found").
if command -v zoxide &>/dev/null; then
  eval "$(zoxide init zsh)"
fi

# ─── Environment Variables ──────────────────────────────────────────────────
# Neovim only if it is there, so the edit helpers still work without it
if (( $+commands[nvim] )); then default_editor=nvim; else default_editor=vim; fi
export EDITOR="${EDITOR:-$default_editor}"
export VISUAL="${VISUAL:-$default_editor}"
unset default_editor
export GPG_TTY="${TTY:-$(tty 2>/dev/null || echo '')}"

# ─── Useful Aliases ─────────────────────────────────────────────────────────
alias c='clear'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'

# Pipe shortcuts
alias -g H='| head'
alias -g T='| tail'
alias -g G='| grep'
alias -g L='| less'
alias -g CNT='| wc -l'

# Quick edit configs
alias zshrc='${EDITOR:-nvim} ~/.zshrc'
alias zshreload='exec zsh'
alias zc='rm -f ~/.zcompdump*; exec zsh'  # Clear completion cache

# Agent and files side by side: the Neovim folder view opens in a pane on the
# right, and Claude Code starts here. Anything typed after `pair` goes to
# claude (pair --resume). The folder view then follows the session into a
# worktree (claude/follow-agent.sh). Panes are Rex's; elsewhere this is claude.
function pair() {
  # Checked first, so a pane is never opened beside a command that is not there.
  if (( ! $+commands[claude] )); then
    echo "pair: Claude Code (the claude command) is not installed."
    return 1
  fi
  if [[ -n "$REX_BLOCK" ]] && (( $+commands[rex] && $+commands[nvim] )); then
    # One folder view to a tab: a second `pair` there uses the one already open.
    # (Not checked without jq; then a second one opens.)
    local open=0
    if (( $+commands[jq] )); then
      open=$(rex api call -s "$REX_BLOCK" session.view 2>/dev/null | jq --arg me "$REX_BLOCK" '
        [ .windows[] | select(any(.layers[].blocks[]; .block_id == $me))
          | .layers[].blocks[] | select(.label == "files") ] | length' 2>/dev/null)
    fi
    if (( ${open:-0} == 0 )); then
      rex split -b "$REX_BLOCK" -c "$PWD" --ratio 20 --focus=false --label files -- nvim >/dev/null \
        || echo "pair: could not open the folder view beside this pane."
    fi
  else
    echo "pair: the folder view beside Claude Code needs Rex and Neovim; starting Claude Code alone."
  fi
  claude "$@"
}

# Quick question: searchable list of keys and commands (Rex, Neovim, lazygit,
# aliases). In Rex it opens in a floating pane, the same one Cmd+/ opens.
function qq() {
  if [[ -n "$REX_BLOCK" ]] && command -v rex &>/dev/null; then
    rex do quick_help
  elif command -v nvim &>/dev/null; then
    NVIM_FILE_PANE=help nvim
  else
    echo "qq: the quick-help list needs Neovim, which is not installed."
    return 1
  fi
}

# Add new alias helper (aa = add alias)
# Opens ~/.zshrc.local for machine-specific aliases
function aa() {
  local local_config="$HOME/.zshrc.local"

  # Create ~/.zshrc.local with template if it doesn't exist
  if [[ ! -f "$local_config" ]]; then
    cat > "$local_config" << 'EOF'
#
# Machine-Specific Zsh Configuration
# This file is sourced by ~/.zshrc and is NOT version controlled
#

# ─── Custom Aliases ─────────────────────────────────────────────────────────
# Add your personal aliases here
# Example: alias myalias='some command'


# ─── Custom Functions ───────────────────────────────────────────────────────
# Add your personal functions here


# ─── Git Aliases ────────────────────────────────────────────────────────────
# Add machine-specific git aliases here


# ─── Environment Variables ──────────────────────────────────────────────────
# Add machine-specific environment variables here
# Example: export MY_VAR="value"

EOF
    echo ""
    echo "  ✓ Created $local_config"
  fi

  echo ""
  echo "  Opening: $local_config"
  echo "  (Machine-specific aliases)"
  echo ""

  # Open editor with fallback chain
  ${EDITOR:-${VISUAL:-nano}} "$local_config"

  # Reload shell config
  echo ""
  echo "  Reloading shell configuration..."
  source ~/.zshrc
  echo "  ✓ Done! Your new aliases are now available."
  echo ""
}

# Add environment variable helper (aev = add environment variable)
# Opens ~/.secrets for API keys and tokens
function aev() {
  local secrets_file="$HOME/.secrets"

  # Create ~/.secrets with template if it doesn't exist
  if [[ ! -f "$secrets_file" ]]; then
    cat > "$secrets_file" << 'EOF'
#
# Environment Variables & Secrets
# This file is sourced by ~/.zshrc and is NOT version controlled
# SECURITY: chmod 600 - only you can read/write
#

# ─── API Keys ──────────────────────────────────────────────────────────────
# export OPENAI_API_KEY="sk-..."
# export ANTHROPIC_API_KEY="sk-ant-..."

# ─── Tokens ────────────────────────────────────────────────────────────────
# export GITHUB_TOKEN="ghp_..."
# export NPM_TOKEN="npm_..."

# ─── Other Secrets ─────────────────────────────────────────────────────────

EOF
    chmod 600 "$secrets_file"
    echo ""
    echo "  ✓ Created $secrets_file (chmod 600)"
  fi

  echo ""
  echo "  Opening: $secrets_file"
  echo "  (Environment variables & secrets)"
  echo ""

  ${EDITOR:-${VISUAL:-nano}} "$secrets_file"

  echo ""
  echo "  Reloading secrets..."
  source "$secrets_file"
  echo "  ✓ Done! Your new environment variables are now available."
  echo ""
}

# Diff function using git's diff
function diff() {
  git --no-pager diff --color=auto --no-ext-diff --no-index "$@"
}

# Terminal settings
# Fixes <Return> key issues with some keyboards. stty needs a real terminal.
if [[ -t 0 ]]; then stty icrnl; fi

# ─── Profiling (uncomment to debug slow startup) ────────────────────────────
# zprof
