# Neovim, Rex and working beside Claude Code

How the editor side of these dotfiles is put together. Read this before
changing `home/.config/nvim/`, `home/.config/rex/`, `claude/follow-agent.sh`,
`claude/amp-window.sh` or `etc/claude_hooks.sh`. It lives here, not in `CLAUDE.md`, because that file
is loaded whole into every session.

Neovim is configured in one file, `home/.config/nvim/init.lua`; the whole
`nvim/` folder is symlinked to `~/.config/nvim` like every other entry of
`home/.config/`. It is a reading-and-hand-editing setup for working beside
coding agents that run in their own terminal panes.

## Neovim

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
- **Check after edits**: `nvim --headless -c 'messages' -c 'qa'` prints any
  error from loading the settings. It quits before the start-up screens run, so
  the folder view, the search pane and the help pane still need trying by hand.
  It also installs any add-on newly listed in `init.lua` — unpinned, at its
  newest revision; the lockfile only pins what it already lists.
- **Works without its helpers**: no Rex → files float in a window inside Neovim;
  no `fd` → the search lists files only; no `rg` → text search says so; no
  `tree-sitter` → no parsers are built; add-ons cannot be fetched → plain Neovim
  with the basic options, and the lockfile is put back as it was.

## Rex

- `home/.config/rex/init.lua` holds the three floating-pane actions (Cmd+P
  search, Cmd+/ help, Cmd+Shift+G lazygit) and `lazygit.yml` the edit key used
  there. `quick-help.txt` beside Neovim's `init.lua` is a hand-kept list of the
  key bindings: change a binding, change its row. `qq` in `home/.zshrc.sh`
  opens the same list.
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

## The folder view follows Claude Code

- `pair` (`home/.zshrc.sh`) opens the folder view beside Claude Code, once to
  a tab: a second `pair` there reuses the folder view already open.
- `claude/follow-agent.sh`, linked into `~/.claude/` and run by three Claude
  Code hooks (SessionStart, CwdChanged, and PostToolUse on
  EnterWorktree|ExitWorktree), hands the hook's JSON to every listening Neovim.
  A session started from inside another one (a second `claude` among the
  script's parent processes) is not followed.
- `~/.claude/settings.json` is the person's own and is never linked:
  `etc/claude_hooks.sh`, run by `bootstrap.sh` and `upgrade.sh`, adds the
  missing entries with `jq` after asking, and writes nothing unless the result
  still holds every key the file had.
- A Neovim in the same Rex tab as the session moves between projects only:
  when the session's folder is in another project (another git root — a
  worktree is one), it changes its working folder to the top of that project
  and drops the TypeScript server it had for the one it left. A `cd` into a
  subfolder of the same project is ignored on purpose.
- **A removed folder is left.** An agent that is done removes its worktree,
  and a Neovim still in it has no working folder at all (`vim.uv.cwd()` is
  nil, `getcwd()` is empty). It moves to the project of the nearest folder
  that is still there: at once when the project watcher reports the removal
  (before the folder view's own check 100 ms later, which fails on a missing
  folder), otherwise the next time Neovim is used or started. A hook call
  that arrives first moves it to the session's folder as usual. The shell
  does the same before each prompt (`_leave-removed-folder` in
  `terminal/start.sh`), going to the nearest folder still there, not to the
  top of a project; a folder that was only renamed is not left.
- CwdChanged fires for a `cd` but not for EnterWorktree or ExitWorktree (tried
  with Claude Code 2.1.358); for those only the PostToolUse entry fires, and
  its `cwd` is already the folder the session moved to.
- **Floating panes opened from the Claude Code pane.** Rex starts a floating
  pane in the folder of the program in the pane the key was pressed in, and
  Claude Code's own process never leaves the folder it was started in. So the
  hook script also notes the session's folder in
  `~/.local/state/claude-code/folder-<pane>` (the Claude Code process id, then
  the folder; needs `jq`), and `float()` in Rex's `init.lua` uses the note when
  its process id is the one running in the pane. Notes of ended sessions are
  removed the next time the hook runs.

## Amp's reviews in a window

- `claude/amp-window.sh`, linked into `~/.claude/`, shows Amp at work for the
  `se` plugin (its `scripts/consult`). `home/.zshenv.sh` names it in
  `SE_CONSULT_WINDOW`, in Rex only. The plugin decides what Amp is asked, in
  which thread and in which folder, and reads the answer from the thread; the
  script only opens the pane, types one line and says whether Amp is at work.
  The plugin's README describes the three calls.
- **The review has to run inside the window.** Amp refuses a thread that is
  open in another Amp, and a window opened on a thread a script is running
  shows nothing (tried 2027-01-01).
- **Where the panes go:** the first opens to the right of Claude Code. When
  another thread needs one while that is in use, it goes below the first. In use
  means: a review is waiting for its answer there, Amp is at work, or there is
  text in its input box. A pane that is not in use is closed for the next
  thread, so that they do not pile up; what was said stays in the Amp thread.
- They are noted in `~/.local/state/claude-code/amp-window-<Claude Code pane>`,
  one line each: the pane, its thread and the process of the review that asked
  last. While that process lives, the pane is not taken. `amp-lock-<pane>` is
  there for a second at most, while a review chooses its pane.
- **It reads Amp's screen**, as Amp has no other way to ask: the bottom edge of
  the input box is a plain `╰──` while Amp waits and holds a word such as
  `Streaming` while it works, and text above it between `│` is a line being
  typed. If a new Amp draws this differently, `ask` fails, closes the pane it
  opened and the plugin runs Amp out of sight: look here first when the window
  stops appearing.
- **A window that was there already is never closed for a failure**, as the
  person may be in the middle of something, such as a question Amp asks them.
  It keeps its thread to itself, so that one review runs out of sight in a
  thread of its own; the next one goes on in the window's.
- A line being typed, or a turn still running, gets 20 seconds; then the request
  is typed after it. Esc twice is how Amp is stopped.
- Like the folder view, it leaves sessions started from inside another one
  alone.
