# dotfilesv2

![Terminal Quick Reference](image.png)

Modern, fast Zsh configuration for macOS (Apple Silicon & Intel). Optimized for sub-100ms startup with beautiful prompt, smart navigation, and enhanced git workflow.

## Features

### Fast Shell Startup
- **Target: <100ms** initialization time
- Lazy loading for heavy tools (fnm, pyenv)
- Optimized completion caching
- No unnecessary plugins or bloat

### Beautiful Prompt (Starship)
- Git branch and status at a glance
- Language version detection (Node.js, Python, Rust)
- Command duration for slow commands
- Minimal, informative, fast

### Smart Navigation
- **zoxide** — Jump to directories by partial name (`z proj` → `~/projects/myproject`)
- **fzf** — Fuzzy search for files, history, and directories
- Auto-cd, directory stack, and path expansion

### Enhanced Git Workflow
- 40+ git aliases for common operations
- Interactive functions with safety prompts
- Fuzzy branch checkout with fzf
- Color-coded output

### Modern CLI Tools
- **eza** — Better `ls` with git status
- **bat** — Better `cat` with syntax highlighting
- **ripgrep** — Fast grep replacement
- **fd** — Fast find replacement
- **git-delta** — Beautiful git diffs

### Zsh Enhancements
- Syntax highlighting (commands turn red if invalid)
- Autosuggestions from history
- Intelligent tab completion with fuzzy matching
- Case-insensitive completions

## Requirements

- macOS (Apple Silicon or Intel)
- Zsh (default on macOS)
- [Homebrew](https://brew.sh)
- Git

## Installation

### One-Liner Install

```bash
curl -fsSL https://raw.githubusercontent.com/UD-UD/dotfilesv2/master/setup.sh | bash
```

Or with a custom install location:

```bash
curl -fsSL https://raw.githubusercontent.com/UD-UD/dotfilesv2/master/setup.sh | DOTFILES_DIR=~/my-dotfiles bash
```

### Quick Start (Manual)

```bash
# Clone the repository
git clone https://github.com/UD-UD/dotfilesv2.git ~/dotfilesv2
cd ~/dotfilesv2

# Run the bootstrap script
./bootstrap.sh
```

The bootstrap script will:
1. Check your shell (zsh required)
2. Pick a backup folder for anything the symlinks replace
3. **Prompt for your git identity** (name, email, GitHub username)
4. Initialize git submodules (zsh plugins)
5. Create symlinks
6. Optionally install packages via Homebrew

### Manual Installation

```bash
# 1. Clone the repo
git clone https://github.com/UD-UD/dotfilesv2.git ~/dotfilesv2
cd ~/dotfilesv2

# 2. Initialize git submodules (zsh plugins)
git submodule update --init --recursive

# 3. Create .gitconfig from template (fill in your info)
cp home/.gitconfig.template home/.gitconfig
# Edit home/.gitconfig with your name, email, GitHub username

# 4. Install Homebrew packages
./install/install.sh

# 5. Create symlinks
./etc/symlink_dotfiles.sh

# 6. Restart your terminal
exec zsh
```

### Backup First

The symlink step never deletes a real file or folder: after asking, it moves it
to `~/dotfiles_backup_YYYYMMDD_HHMMSS/HOME/`. You can also take a backup by hand
before making changes:

```bash
./etc/backup.sh
```

To revert if something breaks:

```bash
./etc/revert.sh ~/dotfiles_backup_YYYYMMDD_HHMMSS
```

Reverting puts the files under `HOME/` back and removes the links into this repo.
It never changes the repo itself (use git for that).

### Upgrading

Keep everything up to date with the upgrade script:

```bash
./upgrade.sh
```

This will:
- Pull latest dotfiles changes
- Link anything the repo has added since this machine was set up
- Update zsh plugins (git submodules)
- Upgrade Homebrew packages (starship, zoxide, fzf, etc.)
- Offer to switch on the Claude Code hooks (see "Working beside Claude Code")

The upgrade that first brings in a newer `upgrade.sh` still runs the old one to
its end, so run it a second time to get the steps that were added.

## Usage

### Quick Reference

Type `h` in your terminal to see all available shortcuts:

```bash
h          # Show full quick reference
h git      # Show all git aliases
h fzf      # Show fzf shortcuts
h theme    # Show your Ghostty themes
```

### Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| `Ctrl+R` | Fuzzy search command history |
| `Ctrl+T` | Fuzzy search files |
| `Alt+C` | Fuzzy cd into subdirectory |
| `Tab` | Autocomplete (twice for menu) |
| `→` or `End` | Accept autosuggestion |

### Navigation

| Command | Action |
|---------|--------|
| `z <partial>` | Jump to frecent directory |
| `zi` | Interactive directory picker |
| `..` | Go up one directory |
| `...` | Go up two directories |
| `....` | Go up three directories |

### File Listing (eza)

| Command | Action |
|---------|--------|
| `ls` | List with colors |
| `l` | List in one column, hidden files |
| `ll` | List with details + git status |
| `la` | List all with details |
| `tree` | Tree view |

`eza` answers when you type these. Claude Code and scripts, which have no
terminal, get the plain `ls` from the first four; `tree` is always `eza`.

### Git Shortcuts

| Command | Action |
|---------|--------|
| `gs` | `git status -sb` (short) |
| `ga <file>` | `git add` |
| `gaa` | `git add --all` |
| `gc` | `git commit -v` |
| `gcm "msg"` | `git commit -m "message"` |
| `gco <branch>` | `git checkout` |
| `gcof` | Fuzzy checkout branch (fzf) |
| `gsw <branch>` | `git switch` |
| `gb` | `git branch` |
| `gp` | `git push` |
| `gl` | `git pull --rebase` |
| `gf` | `git fetch --all --prune` |
| `gd` | `git diff` |
| `gds` | `git diff --staged` |
| `glog` | Pretty git log graph |
| `gsta` | `git stash push` |
| `gstp` | `git stash pop` |

### Interactive Git Functions

```bash
gu              # Show current git user (local & global)
gundo           # Reset local branch to match remote (interactive)
gundo-remote    # Delete last commit(s) from remote (interactive)
gnew <branch>   # Create new branch from main and push
```

### Pipe Shortcuts (Global Aliases)

```bash
cmd H      # Pipe to head (first 10 lines)
cmd T      # Pipe to tail (last 10 lines)
cmd G      # Pipe to grep
cmd L      # Pipe to less
cmd CNT    # Count lines (wc -l)
```

### Terminal Appearance (Ghostty)

Two commands change how Ghostty looks without editing the config by hand.

```bash
gtheme                    # list your themes
gtheme opencode-dark      # apply to this session, instantly
gtheme -a opencode-dark   # apply to every open session
gtheme -r                 # back to the configured theme

gfont                     # toggle the low-DPI font (CommitMono), then press ⌘⇧,
gfont on | gfont off      # force it on or off
```

They work differently on purpose, because Ghostty treats colors and fonts
differently. Colors are per-surface terminal state that a program can set with
escape sequences, so `gtheme` retimes a live session with no reload — it reads a
theme file and replays it as OSC sequences. Fonts belong to the renderer and have
no escape sequence at all, so `gfont` writes an override file that the config
includes and the change lands on reload, which Ghostty applies to *every* window.
There is no per-session font switch to be had.

`gtheme` works with your own themes and all ~465 that ship with Ghostty
(`ghostty +list-themes`), including names with spaces: `gtheme "Catppuccin Mocha"`.

## Terminal Apps: What Works Where

The shell and Neovim setup is the same in every terminal. Three apps are
supported: **Rex**, **Ghostty** and **iTerm2**. What differs is anything that
needs the terminal app itself to open a pane, restore a session or change its
own look. Nothing breaks when an app is missing: each feature below falls back
to the next best thing, or is simply not offered.

| Feature | Rex | Ghostty | iTerm2 |
|---|---|---|---|
| Shell: prompt, aliases, git helpers, `z`, Ctrl+R / Ctrl+T | Yes | Yes | Yes |
| Neovim: folder view, search, git marks, review, formatted Markdown, code colouring | Yes | Yes | Yes |
| Opening a file from the folder view | Floating pane of the app, over the whole tab | Floating window inside Neovim | Floating window inside Neovim |
| Find a file or folder, inside Neovim (Ctrl+P) | Yes, in a floating pane | Yes, inside Neovim | Yes, inside Neovim |
| Find a file or folder from any pane (Cmd+P) | Yes | No | No |
| Quick help list | Cmd+/ or `qq`, in a floating pane | `qq`, or Space q in Neovim (full screen) | `qq`, or Space q in Neovim (full screen) |
| Lazygit | Cmd+Shift+G, in a floating pane; `e` opens Neovim beside it | Type `lazygit`; `e` opens git's editor | Type `lazygit`; `e` opens git's editor |
| `pair`: Claude Code with the folder view in a pane beside it | Yes | Starts Claude Code alone | Starts Claude Code alone |
| Folder view follows Claude Code into a worktree | Yes, for a folder view in the same tab | No | No |
| Amp's code reviews, asked for by Claude Code, run in a pane beside it | Yes, with the `se` plugin | No: they run out of sight | No: they run out of sight |
| Claude and Amp sessions come back after a restart | Yes | No | No |
| Live theme switch (`gtheme`) and low-DPI font (`gfont`) | No | Yes | No |
| Look (font, theme, icons) set up by this repo | Settings file only; fonts and theme are set in the app | Yes: config and four themes | No: set a Nerd Font and a theme in the app |

Notes:

- Command-key shortcuts belong to the terminal app, so Neovim never sees them.
  Inside Neovim use Ctrl+P; Cmd+P is a Rex shortcut.
- In Ghostty and iTerm2 the floating file window, the search and the help list
  all live inside the one Neovim, so there is nothing to keep in step and no
  second Neovim is started.
- The Rex column is the one exercised while building this. The other two follow
  from how it is built — Neovim run with Rex hidden takes the same path — but
  each app's own look was not checked there.

### Working beside Claude Code (Rex)

`pair` splits the pane: Claude Code stays on the left, the Neovim folder view
opens on the right. Anything after `pair` goes to `claude` (`pair --resume`).
Running `pair` again in the same tab reuses the folder view that is already
open.

When Claude Code moves into another project — a git worktree it starts work in,
or back out of one — the folder view in the same tab moves to the top of that
project, and so do the searches and lazygit opened from either pane, since each
starts in the folder its pane is in. Stepping into a subfolder of the same
project does not move it. This needs three entries in Claude Code's own settings.
Setup and upgrade offer to add them; to do it at any other time, run:

```bash
./etc/claude_hooks.sh
```

It adds only what is missing, asks first, changes nothing else in the file and
keeps a copy of it as it was. To add them by hand instead, these go in the
`hooks` of `~/.claude/settings.json`:

```json
"SessionStart": [{ "hooks": [{ "type": "command", "command": "\"$HOME\"/.claude/follow-agent.sh 2>/dev/null || true", "async": true, "timeout": 10 }] }],
"CwdChanged":   [{ "hooks": [{ "type": "command", "command": "\"$HOME\"/.claude/follow-agent.sh 2>/dev/null || true", "async": true, "timeout": 10 }] }],
"PostToolUse":  [{ "matcher": "EnterWorktree|ExitWorktree", "hooks": [{ "type": "command", "command": "\"$HOME\"/.claude/follow-agent.sh 2>/dev/null || true", "async": true, "timeout": 10 }] }]
```

If `SessionStart` is already there, add the entry to its list instead.

### Watching Amp review code (Rex)

With the [`se` plugin](https://github.com/UD-UD/staff-engineer-plugin) for
Claude Code, Amp reviews what Claude wrote. In Rex that review runs in Amp's own
window, in a pane beside Claude Code that opens by itself and leaves the keyboard
where it is. Watch it, or type your own thoughts into it: Amp takes them into
account, and can read the code there afterwards too. A second review of the same
branch goes on in the same window. Esc twice stops a review; closing its pane
does not, it then finishes out of sight.

Two reviews at once are stacked, the second below the first. A pane nobody is
using is taken for the next review, so they do not pile up.

Nothing needs to be set up beyond the links that setup and upgrade make. To have
reviews run out of sight, put `export SE_CONSULT_WINDOW=` (with nothing after the
`=`) in `~/.zshenv.local`.

## Directory Structure

```
dotfilesv2/
├── home/                    # Files symlinked to $HOME
│   ├── .zshrc.sh           # Main shell config (→ ~/.zshrc)
│   ├── .zshenv.sh          # Environment vars (→ ~/.zshenv)
│   ├── .zlogin.sh          # Login shell config (→ ~/.zlogin)
│   ├── .gitconfig.template # Git config template (committed)
│   ├── .gitconfig          # Your git config (gitignored, created during setup)
│   ├── .gitignore          # Global gitignore (→ ~/.gitignore)
│   ├── .hushlogin          # Suppress "Last login" message
│   └── .config/
│       ├── nvim/           # Neovim settings + add-on lockfile
│       ├── rex/            # Rex terminal settings (init.lua)
│       └── starship.toml   # Prompt configuration
├── terminal/               # Shell modules (sourced by .zshrc)
│   ├── start.sh            # Core options, aliases, h() help
│   ├── completion.sh       # Zsh completion system
│   ├── git-alias.sh        # Git shortcuts and functions
│   ├── zsh-syntax-highlighting/   # Git submodule
│   ├── zsh-autosuggestion/        # Git submodule
│   └── zsh-completions/           # Git submodule
├── install/
│   └── install.sh          # Interactive Homebrew installer
├── etc/
│   ├── symlink_dotfiles.sh # Creates symlinks
│   ├── claude_hooks.sh     # Adds the Claude Code hook entries
│   ├── backup.sh           # Backup before changes
│   └── revert.sh           # Revert to backup
├── docs/
│   └── neovim-and-rex.md   # How the Neovim, Rex and Claude Code side fits together
├── bootstrap.sh            # Full setup script
└── CLAUDE.md              # AI assistant context
```

## Customization

### Git Identity

Your git name, email, and GitHub username are collected during `bootstrap.sh` and stored in `home/.gitconfig` (which is gitignored to keep PII out of the repo).

To reconfigure:

```bash
# Re-run bootstrap and answer y to "Reconfigure git user info?"
# (only your name, email and GitHub username change; other settings stay)
./bootstrap.sh

# Or edit directly
$EDITOR ~/dotfilesv2/home/.gitconfig
```

### Local Overrides

Create `~/.zshrc.local` for machine-specific settings:

```bash
# ~/.zshrc.local
export DOTFILES="$HOME/my-custom-path/dotfilesv2"

# Work-specific aliases
alias deploy='./scripts/deploy.sh'
```

### Change Prompt Appearance

Edit `home/.config/starship.toml`. See [Starship documentation](https://starship.rs/config/).

### Add New Aliases

Edit `terminal/start.sh` (general) or `terminal/git-alias.sh` (git-specific).

### Add Homebrew Packages

Edit `install/install.sh`:
1. Add package name to `packages` array
2. Add description to `descriptions` array (same index)

## Packages Installed

### Shell Tools
- `starship` — Cross-shell prompt
- `zoxide` — Smart directory jumper
- `fzf` — Fuzzy finder

### Modern CLI Replacements
- `eza` — Better ls
- `bat` — Better cat
- `ripgrep` — Better grep
- `fd` — Better find

### Development
- `git` — Version control
- `git-delta` — Beautiful diffs
- `gh` — GitHub CLI
- `neovim` — Modern vim
- `lazygit` — Full-screen git UI; Cmd+Shift+G in Rex opens it in a floating pane
- `tree-sitter-cli` — Builds the language parsers Neovim colours code with (on its first start)
- `jq` — Reads and edits JSON; the Claude Code status line and hook set-up use it
- `fnm` — Fast Node.js manager
- `python3` — Python

## Troubleshooting

### Shell won't start

```bash
# Use bash temporarily
/bin/bash

# Or start zsh without config
zsh -f

# Then revert to backup
./etc/revert.sh ~/dotfiles_backup_YYYYMMDD_HHMMSS
```

### Terminal: Ghostty

The recommended terminal is **[Ghostty](https://ghostty.org)**. A ready-made config
ships at `home/.config/ghostty/config` and is symlinked to `~/.config/ghostty/config`
automatically during setup (no extra steps). It sets SF Mono with a Nerd Font icon
fallback, the `vscode-dark-2026` theme, and `macos-option-as-alt` so fzf's `Alt+C`
and the emacs Alt-key bindings work. Shell integration (directory tracking, prompt
marks) is auto-injected by Ghostty — nothing to configure. Run
`ghostty +validate-config` after editing the config.

Themes live in `home/.config/ghostty/themes/` and are selectable by filename;
`gtheme` switches a running session without a reload. See
[Terminal Appearance](#terminal-appearance-ghostty).

**Non-Retina displays:** SF Mono assumes Retina and ships almost no low-DPI
hinting, so below roughly 120 PPI its stems fall between pixels and render
unevenly — macOS removed subpixel antialiasing in Mojave, so nothing snaps them
back to the grid. Run `gfont` to swap in CommitMono, which is hinted for low DPI,
plus `font-thicken`. It writes `font-override.conf` next to the config (gitignored)
and takes effect on `⌘⇧,`.

If icons render as empty boxes, install the fallback font:
`brew install --cask font-symbols-only-nerd-font` (also offered by
`./install/install.sh`, alongside `font-commit-mono`).

### Colors not showing

Make sure your terminal supports 256 colors (Ghostty and most modern terminals do by
default). For iTerm2, enable "Report Terminal Type" as `xterm-256color`.

### Slow startup

Check startup time:

```bash
time zsh -i -c exit
```

If >100ms, check for slow tool initializations in `.zshrc`.

### Git submodules empty

```bash
git submodule update --init --recursive
```

## License

MIT

## Credits

- [Starship](https://starship.rs) — Prompt
- [zoxide](https://github.com/ajeetdsouza/zoxide) — Smart cd
- [fzf](https://github.com/junegunn/fzf) — Fuzzy finder
- [eza](https://github.com/eza-community/eza) — Modern ls
- [bat](https://github.com/sharkdp/bat) — Modern cat
