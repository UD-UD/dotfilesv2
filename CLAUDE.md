# Dotfiles Project - Claude Code Context

## Overview

This is a modern Zsh dotfiles configuration for macOS (Apple Silicon & Intel). The setup prioritizes **fast startup time (<100ms)** while providing a feature-rich terminal experience.

## Directory Structure

```
dotfilesv2/
├── home/                    # Files symlinked to $HOME
│   ├── .zshrc.sh           # Main shell config (→ ~/.zshrc)
│   ├── .zshenv.sh          # Environment vars (→ ~/.zshenv)
│   ├── .zlogin.sh          # Login shell config (→ ~/.zlogin)
│   ├── .gitconfig.template # Git config template (committed, no PII)
│   ├── .gitconfig          # Generated from template (gitignored)
│   ├── .gitignore          # Global gitignore (→ ~/.gitignore)
│   ├── .hushlogin          # Suppress "Last login" message (→ ~/.hushlogin)
│   └── .config/
│       ├── nvim/           # Neovim settings (→ ~/.config/nvim)
│       ├── rex/            # Rex terminal settings (→ ~/.config/rex)
│       └── starship.toml   # Prompt config (→ ~/.config/starship.toml)
├── terminal/               # Shell modules (sourced by .zshrc.sh)
│   ├── start.sh            # Core options, history, aliases, h() help
│   ├── completion.sh       # Zsh completion system
│   ├── git-alias.sh        # Git shortcuts and functions
│   ├── zsh-syntax-highlighting/   # Git submodule
│   ├── zsh-autosuggestion/        # Git submodule
│   └── zsh-completions/           # Git submodule
├── install/
│   └── install.sh          # Interactive Homebrew package installer
├── etc/
│   ├── symlink_dotfiles.sh # Creates symlinks from home/ to ~/
│   ├── claude_hooks.sh     # Adds the Claude Code hook entries (asks first)
│   ├── backup.sh           # Backup before changes
│   └── revert.sh           # Revert to backup
├── git/
│   ├── git-setup.sh        # Initialize new repos
│   └── git-summary.sh      # Commit statistics
├── setup.sh                # Remote curl installer (clones + bootstraps)
├── bootstrap.sh            # Full setup for new machines
└── upgrade.sh              # Update packages, plugins, and repo
```

## Key Files

### home/.zshrc.sh
Main entry point. **Load order is critical** for proper initialization:

1. **~/.zshrc.local** (loaded FIRST) - Your custom overrides, Homebrew paths
2. **~/.secrets** (loaded EARLY) - API keys, tokens (chmod 600)
3. **Homebrew detection** - Only if not already available
4. **Dotfiles path detection**
5. `terminal/start.sh` (options, history, aliases)
6. `terminal/completion.sh` (compinit)
7. Syntax highlighting (before autosuggestions)
8. Autosuggestions
9. Git aliases
10. fzf, fnm (skipped if nvm is configured), zoxide
11. Starship prompt (must be last)

**Important:** Local overrides load FIRST to ensure custom configurations (like Homebrew paths) take precedence over dotfiles defaults.

### terminal/start.sh
Core shell configuration:
- Directory navigation options (AUTO_CD, PUSHD_*)
- History settings (50k lines, dedup, share)
- LS_COLORS and aliases
- Modern tool aliases (eza, bat) if installed

### terminal/completion.sh
Completion system with:
- Daily compinit regeneration (performance)
- Fuzzy matching
- Case-insensitive completion
- SSH host completion from known_hosts

### terminal/git-alias.sh
Git workflow shortcuts:
- `gs` = status, `ga` = add, `gc` = commit
- `gco` = checkout, `gsw` = switch
- `glog` = pretty log graph
- fzf integration: `gcof` (fuzzy checkout)

### install/install.sh
Interactive package installer:
- Detects Apple Silicon vs Intel
- Shows package status (installed/outdated/missing)
- Asks for confirmation before each action
- Packages: starship, zoxide, fzf, eza, bat, ripgrep, fd, git-delta, gh, fnm, neovim, lazygit, tree-sitter-cli, jq

## Migration & Custom Configuration Preservation

### First-Time Installation

When installing these dotfiles on a machine with existing configurations, the bootstrap process automatically preserves your custom settings:

**1. Migration Script Runs First**
```bash
./etc/migrate_custom_configs.sh
```
- Extracts custom aliases, functions, exports, and PATH additions
- Identifies API keys and secrets
- Detects installed system tools (Homebrew, nvm, pyenv, etc.)
- Creates `~/dotfiles_migration_YYYYMMDD_HHMMSS.sh` for review

**2. You Review and Decide**
- Open the migration file to see what was found
- Copy wanted configs to `~/.zshrc.local` or `~/.secrets`
- System-level tools (Homebrew) are auto-detected - no action needed

**3. Bootstrap Continues**
- Symlinks new dotfiles; a real file or folder already in the way is moved to
  `~/dotfiles_backup_YYYYMMDD_HHMMSS/HOME/<same path>`, never deleted
- Your custom configs in `~/.zshrc.local` take precedence

### Custom Homebrew Installations

**Automatic Detection**: The dotfiles auto-detect custom Homebrew locations.

If you have Homebrew in a non-standard location (e.g., `~/.homebrew`, `/custom/brew`):

**IMPORTANT:** Custom Homebrew MUST be in `~/.zshenv.local` (NOT `.zshrc.local`)

1. Create `~/.zshenv.local` BEFORE installing dotfiles:
   ```bash
   # Custom Homebrew location
   if [[ -f "$HOME/.homebrew/bin/brew" ]]; then
     eval "$($HOME/.homebrew/bin/brew shellenv)"
   fi
   ```

2. Or let the migration script extract it for you

**Why `.zshenv.local`?**
- `.zshenv` loads in ALL shells (interactive and non-interactive)
- `.zshrc` only loads in interactive shells
- Homebrew paths needed everywhere
- `.zshenv.local` loads FIRST before dotfiles

**How it works:**
- `.zshenv.local` loads FIRST in all shells
- Sets your custom Homebrew path and `$HOMEBREW_PREFIX`
- Then `.zshenv` checks if `brew` exists
- Sees it's already available → skips initialization
- Your custom installation preserved ✓

**Supported scenarios:**
- ✓ Standard Apple Silicon: `/opt/homebrew`
- ✓ Standard Intel: `/usr/local`
- ✓ Custom location: `~/homebrew`, `~/.homebrew`, `/anywhere/brew`
- ✓ Multiple Homebrew installations (via `~/.zshrc.local`)

### Local Overrides Pattern

The dotfiles support three local override files (none are version controlled):

**~/.zshenv.local** (system-level, loaded FIRST in ALL shells)
```bash
# Custom Homebrew location (MUST be here, not in .zshrc.local)
if [[ -f "$HOME/.homebrew/bin/brew" ]]; then
  eval "$($HOME/.homebrew/bin/brew shellenv)"
fi

# Other system-level environment variables needed in all shells
export JAVA_HOME="/custom/java"
export PATH="/custom/bin:$PATH"
```

**When to use:** System paths, package managers, essential env vars needed by **all** shells (interactive and non-interactive)

**~/.zshrc.local** (interactive shells only)
```bash
# Custom aliases (override dotfiles defaults)
alias gs='git status -sb'  # Overrides dotfiles gs alias

# Custom functions
myfunction() {
  echo "Custom function"
}

# Interactive shell variables
export MY_CUSTOM_VAR="value"

# Node version manager (if using nvm instead of fnm)
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"
```

**When to use:** Aliases, functions, interactive shell configs

**~/.secrets** (API keys, chmod 600, loaded early)
```bash
# API Keys
export OPENAI_API_KEY="sk-..."
export ANTHROPIC_API_KEY="sk-ant-..."
export GITHUB_TOKEN="ghp_..."

# Keep this file secure
# chmod 600 ~/.secrets
```

**When to use:** Sensitive credentials, API keys, tokens

**Helpers:**
- Run `aa` to edit `~/.zshrc.local` (creates template if missing)
- Run `aev` to edit `~/.secrets` (creates template with chmod 600)
- Manually create `~/.zshenv.local` for system-level configs

**Loading Order:**
```
1. ~/.zshenv.local    (your system paths - ALL shells)
2. ~/.zshenv          (dotfiles system config)
3. ~/.zshrc.local     (your aliases/functions - interactive only)
4. ~/.secrets         (your API keys - interactive only)
5. ~/.zshrc           (dotfiles interactive config)
```

### Migration Philosophy

**These dotfiles are opinionated** - they include specific tools and configurations:
- Starship prompt
- fnm for Node.js by default (nvm wins if configured locally)
- eza, bat, ripgrep, fd
- Specific git aliases and workflows

**When you install:**
1. **System-level things** (Homebrew paths, package managers) - **auto-preserved**
2. **Your custom configs** (aliases, functions, exports) - **extracted for review**
3. **You decide** what to migrate to `~/.zshrc.local`

**Why not auto-merge everything?**
- Prevents conflicts (different aliases with same names)
- Lets you adopt the opinionated defaults
- Cleaner setup - only keep what you need
- You're in control of what carries forward

## Conventions

### Adding New Shell Config
1. Create module in `terminal/newmodule.sh`
2. Source it in `home/.zshrc.sh` (order matters!)
3. Guard with `command -v` if it depends on optional tools

### Adding New Dotfile
1. Add file to `home/` directory
2. Use `.sh` extension for shell files (stripped during symlink)
3. Run `./etc/symlink_dotfiles.sh` to create links

`upgrade.sh` runs the same script after its pull, which is how a file added
here reaches a machine that was set up earlier. Keep the script safe to repeat.

### Files with PII
Files containing personal info (name, email) use a template pattern:
1. `.gitconfig.template` - committed, contains placeholders
2. `.gitconfig` - gitignored, generated during bootstrap with user's info

The `bootstrap.sh` script prompts for name, email, and GitHub username, then generates `.gitconfig` from the template.

### Performance Guidelines
- Use `command -v` instead of `which` (faster)
- Guard optional tools: `if command -v tool &>/dev/null; then`
- Avoid subshells in prompt/precmd hooks
- Use `compinit -C` for cached completion loading

## Testing Changes

### Startup Time
```bash
time zsh -i -c exit    # Target: <100ms
```

### Profile Startup
Uncomment in `.zshrc.sh`:
```bash
zmodload zsh/zprof    # Top of file
zprof                  # Bottom of file
```

### Test Without Breaking Current Shell
```bash
zsh -f                 # Start zsh without any config
source ~/.zshrc        # Load config manually
```

## Git Submodules

Plugins are git submodules, pinned to a commit: their code runs in every new
shell. `./upgrade.sh` syncs to the pinned commits and only moves to the newest
upstream code when asked (the question defaults to No). To move them by hand,
then commit the new pins:
```bash
git submodule update --remote --merge
```

To initialize (after fresh clone):
```bash
git submodule update --init --recursive
```

## Backup & Revert

Before major changes:
```bash
./etc/backup.sh
# Creates: ~/dotfiles_backup_YYYYMMDD_HHMMSS/
```

To revert:
```bash
./etc/revert.sh ~/dotfiles_backup_YYYYMMDD_HHMMSS
```

One layout, shared by `backup.sh`, the symlink script and `revert.sh`: a backup
folder holds the person's own files under `HOME/<path relative to $HOME>`.
Revert copies those back (removing any link on the way first, so nothing is
written through a link into this repo), removes the remaining links into the
repo, and never touches the repo itself.

## Common Tasks

### Show help / quick reference
```bash
h         # Full terminal quick reference
h git     # List all git aliases
h fzf     # Show fzf configuration
```

### Add a new alias
Edit `terminal/start.sh` or `terminal/git-alias.sh`

### Change prompt appearance
Edit `home/.config/starship.toml`

### Add new Homebrew package to installer
Edit `install/install.sh`:
1. Add package name to `packages` array
2. Add description to `descriptions` array (same index)

### Support new tool (like pyenv, rbenv)
Add to `home/.zshrc.sh` with guard:
```bash
if command -v newtool &>/dev/null; then
  eval "$(newtool init zsh)"
fi
```

### Manage Multiple Git Identities

If you have multiple GitHub accounts (personal, work, etc.), the bootstrap script can configure them all. Cloning with `gclone` asks which identity to use; plain `git clone` does not ask and uses the global one.

**During bootstrap:**
- Answer "yes" to "Do you have multiple GitHub identities?"
- Enter each identity (alias, name, email)

**Managing identities later:**
```bash
gidentities      # List all configured identities
gidentity-add    # Add a new identity
```

**How it works:**
- Identities stored in `~/.git-identities`
- `gclone` prompts for identity selection (plain `git clone` does not)
- Selected identity is set in local repo config (not global)
- Your global `.gitconfig` uses the first identity you configured

## Environment

- **Shell**: Zsh (macOS default)
- **Prompt**: Starship
- **Package Manager**: Homebrew
- **Node Version Manager**: nvm if `$NVM_DIR` is set by `~/.zshrc.local`, otherwise fnm
- **Fuzzy Finder**: fzf
- **Directory Jumper**: zoxide

## Dotfiles Path Auto-Detection

The config auto-detects its location, checking in order:
1. `$DOTFILES` environment variable
2. The folder `~/.zshrc` really lives in (it is a symlink into the repo)
3. `~/dotfiles/dotfilesv2`
4. `~/dotfilesv2`

Set `DOTFILES` in `~/.zshrc.local` to override.

## Terminal Appearance

### Suppress "Last login" message
The `.hushlogin` file in `home/` suppresses macOS's "Last login" message.

### Terminal: Ghostty
The primary terminal is **Ghostty**, configured at `home/.config/ghostty/config`.
It deploys automatically — `etc/symlink_dotfiles.sh` symlinks every entry in
`home/.config/` into `~/.config/`, so the whole `ghostty/` directory is linked
without any installer changes. Key points:
- **Font**: `SF Mono` primary + `Symbols Nerd Font Mono` fallback (repeated
  `font-family` lines). SF Mono has no icon glyphs; the fallback supplies the
  Nerd Font icons used by eza/starship/git. Install both fonts via
  `brew install --cask font-symbols-only-nerd-font font-commit-mono`
  (offered by `install/install.sh`).
- **Low-DPI font toggle (`gfont`)**: SF Mono is tuned for Retina and renders
  unevenly at ~109 PPI — macOS dropped subpixel antialiasing in Mojave and SF
  Mono carries almost no low-DPI hinting. `gfont` (in `terminal/ghostty.sh`)
  writes `font-override.conf` next to the config, swapping in CommitMono plus
  `font-thicken`; running it again removes the file. The main config ends with
  `config-file = ?font-override.conf` — `?` means "ignore if missing", and an
  included file loads *after* its includer, so the override wins. Because
  `font-family` is a repeatable key, the override must reset the list with a
  bare `font-family =` first, or it would only append. The override file is
  gitignored (machine-specific) and the change needs a config reload (`⌘⇧,`),
  which applies to every window — Ghostty has no per-session font mechanism.
  Note CommitMono does not show in `ghostty +list-fonts` (its PANOSE table
  omits the monospace flag) but resolves by name; check with `ghostty
  +show-face`.
- **Theme**: `vscode-dark-2026` from `home/.config/ghostty/themes/`. Built-in
  themes are selectable by their exact name from `ghostty +list-themes`; `gtheme`
  switches a live session without a reload (see `terminal/ghostty.sh`).
- **`macos-option-as-alt = true`**: required so the Option key sends Alt —
  otherwise fzf's `Alt+C` and the emacs Alt-word bindings in `terminal/start.sh`
  break (Option would insert composed characters like é/ç).
- **Shell integration is automatic**: Ghostty auto-injects zsh integration
  (OSC 7 cwd tracking, OSC 133 prompt marks, cursor shape). No `.zshrc` edits are
  needed, so we add none — manual sourcing would risk double-loading. The
  `Apple_Terminal`-gated OSC 7 hook in `terminal/start.sh` does not conflict.
- Validate after edits: `ghostty +validate-config`.

### Editor: Neovim
Configured in one file, `home/.config/nvim/init.lua`; the whole `nvim/` folder is
symlinked to `~/.config/nvim` like every other entry of `home/.config/`. It is a
reading-and-hand-editing setup for working beside coding agents that run in
their own terminal panes. Key points:
- **Add-ons use Neovim's built-in installer** (`vim.pack`, Neovim 0.12+), not a
  plugin manager. `nvim-pack-lock.json` beside `init.lua` pins each one to an
  exact revision and **must stay committed** — a new machine installs from it on
  first start. Update with `:lua vim.pack.update()`, then commit the lockfile.
- **Files reload when an agent rewrites them** — a watcher on the git project
  root, in `init.lua`. Buffers with unsaved edits are never reloaded. Events under
  `.git/` are ignored on purpose: git rewrites its index even for read-only
  commands, so reacting to them loops with the review screen's own status check.
- **Language parsers build themselves**: `init.lua` lists the languages; a
  missing parser is built in the background on Neovim's first start, into
  `~/.local/share/nvim/site/` (not in this repo). That needs `tree-sitter-cli`,
  which `install/install.sh` installs.
- **Needs outside the repo**: `ripgrep` and `fd` (search), a Nerd Font
  fallback for icons, and for TypeScript help
  `npm i -g typescript-language-server typescript` (skipped quietly if missing).
- **The background is the terminal's own**, so the editor follows the terminal
  theme; no colour scheme add-on is installed.
- Check after edits: `nvim --headless -c 'messages' -c 'qa'` prints any error from
  loading the settings. It quits before the start-up screens run, so the folder
  view, the search pane and the help pane still need trying by hand. It also
  installs any add-on newly listed in `init.lua` — unpinned, at its newest
  revision; the lockfile only pins what it already lists.
- **Works without its helpers**: no Rex → files float in a window inside Neovim;
  no `fd` → the search lists files only; no `rg` → text search says so; no
  `tree-sitter` → no parsers are built; add-ons cannot be fetched → plain Neovim
  with the basic options, and the lockfile is put back as it was.
- **Rex side** (`home/.config/rex/`): `init.lua` holds the three floating-pane
  actions (Cmd+P search, Cmd+/ help, Cmd+Shift+G lazygit) and `lazygit.yml` the
  edit key used there. `quick-help.txt` beside Neovim's `init.lua` is a
  hand-kept list of the key bindings: change a binding, change its row. `qq` in
  `home/.zshrc.sh` opens the same list.
- **Floating panes are whole Neovims.** Each reports the file it opens to the
  Neovim it was opened from over a socket in Neovim's state folder (only the
  owner can reach it), so the folder view follows.
- **One TypeScript server for all panes.** The server reads the whole project
  (about 3 GB in a large one), so a pane never starts its own. The Neovim the
  panes were opened from owns the only one, and starts it when a pane first
  opens a TypeScript or JavaScript file. A pane has a stand-in LSP client
  (`shared_help`) that passes hover, definition, references, highlight and
  outline requests over the same socket, and receives the error marks. Limits,
  by design: answers describe the file as last saved; no completion in a pane;
  a pane with no Neovim behind it (lazygit's editor, a search opened from a
  shell pane) has no code help. Outside Rex there are no panes, and the one
  Neovim runs the server itself as usual.
- **The folder view follows Claude Code.** `pair` (`home/.zshrc.sh`) opens the
  folder view beside Claude Code. `claude/follow-agent.sh`, linked into
  `~/.claude/` and run by three Claude Code hooks (SessionStart, CwdChanged,
  and PostToolUse on EnterWorktree|ExitWorktree), hands the hook's JSON to
  every listening Neovim. `~/.claude/settings.json` is the person's own and is
  never linked: `etc/claude_hooks.sh`, run by `bootstrap.sh` and `upgrade.sh`,
  adds the missing entries with `jq` after asking, and writes nothing unless
  the result still holds every key the file had. A Neovim in the same Rex tab
  as the session moves between projects only: when the session's folder is in
  another project (another git root — a worktree is one), it changes its
  working folder to the top of that project and drops the TypeScript server
  it had for the one it left. A `cd` into a subfolder of the same project is
  ignored on purpose. CwdChanged is known to fire for a `cd`; whether it also
  fires for EnterWorktree is not documented, hence the PostToolUse entry.

### Starship prompt settings
Key settings in `home/.config/starship.toml`:
- `add_newline = false` - No blank line before prompt
- Shows: directory, git branch/status, language versions, command duration
- Minimal format for fast rendering

### Colors
- **File listings**: Controlled by `LS_COLORS` in `terminal/start.sh`
- **Prompt colors**: Configured in `home/.config/starship.toml`
- **Git diff colors**: Configured in `home/.gitconfig` `[color "diff"]`
- **Syntax highlighting**: Provided by `zsh-syntax-highlighting` submodule

## Troubleshooting

### "brew: command not found" after installation

**Cause**: Homebrew shellenv not loaded in current session

**Fix**:
```bash
# Restart terminal, or:
exec zsh

# Or manually load if custom location:
eval "$(/your/custom/brew/path/bin/brew shellenv)"
```

### Custom Homebrew not being detected

**Symptoms**: `which brew` shows custom location, but `$HOMEBREW_PREFIX` still points to `/opt/homebrew` or `/usr/local`

**Root Cause**: Custom Homebrew in wrong file (`.zshrc.local` instead of `.zshenv.local`)

**Fix**: Create `~/.zshenv.local` (NOT `.zshrc.local`):
```bash
cat > ~/.zshenv.local << 'EOF'
# Custom Homebrew location - loaded FIRST in all shells
if [[ -f "$HOME/.homebrew/bin/brew" ]]; then
  eval "$($HOME/.homebrew/bin/brew shellenv)"
fi
EOF
```

Then reload:
```bash
exec zsh
```

**Verify BOTH match**:
```bash
which brew            # Should show: /Users/you/.homebrew/bin/brew
echo $HOMEBREW_PREFIX # Should show: /Users/you/.homebrew
```

**Why `.zshenv.local`?**
- `.zshenv` loads in ALL shells (before `.zshrc`)
- `.zshrc` only loads in interactive shells
- Custom Homebrew must load FIRST to set `$HOMEBREW_PREFIX` correctly

### Want to use nvm instead of fnm

The dotfiles use `fnm` by default, but `~/.zshrc.local` setting `NVM_DIR` is
enough to switch — `.zshrc` skips fnm entirely when that variable is set, so the
two never run together. No need to uninstall fnm:

**Option 1**: Add to `~/.zshrc.local`:
```bash
# Use nvm instead of fnm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && source "$NVM_DIR/bash_completion"
```

**Option 2**: Uninstall fnm:
```bash
brew uninstall fnm
# Then add nvm config to ~/.zshrc.local as above
```

### Migration file not created

**Run manually**:
```bash
~/dotfiles/dotfilesv2/etc/migrate_custom_configs.sh
```

**Review output**:
```bash
cat ~/dotfiles_migration_*.sh
```

### Want to undo dotfiles installation

**Revert to backup**:
```bash
~/dotfiles/dotfilesv2/etc/revert.sh ~/dotfiles_backup_YYYYMMDD_HHMMSS
```

**Manual cleanup**:
```bash
# Remove symlinks
rm ~/.zshrc ~/.zshenv ~/.zlogin ~/.gitconfig
rm -r ~/.config/starship.toml

# Restore from backup
cp ~/dotfiles_backup_YYYYMMDD_HHMMSS/HOME/.zshrc ~/.zshrc
# ... restore other files
```
