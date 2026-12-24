-- Rex configuration, migrated from Ghostty and iTerm2 on 2026-12-24.
-- Neither source bound any keys; the only changes to Rex's default keymap are
-- the bindings further down. Add bindings here, for example:
--   rex.bind("cmd+d", "pane.split", { direction = "right" })

-- Bring Amp back after a restart. Amp does not tell Rex which conversation it
-- is in, so a pane that was running Amp reopens the latest conversation for
-- its folder rather than the exact one.
rex.set("resume.trust.amp", {
  command = { "amp" },
  detect = true,
  run = { "amp", "last" },
})

-- A restored pane runs "amp last", which the rule above does not match; this
-- one keeps that pane coming back on the restarts after the first.
rex.set("resume.trust.amp_last", {
  command = { "amp", "last" },
  detect = true,
})

-- Tools that open in a floating pane, from any pane. Each starts in the folder
-- of the pane the key was pressed in, and its pane closes when the program
-- ends. All are in the command palette too. A tool that is not installed
-- leaves its pane open on the shell's "command not found", which says why.
--
-- Claude Code never leaves the folder it was started in, even when its session
-- moves into a worktree, so for its pane Rex would name the start folder.
-- claude/follow-agent.sh notes the session's real folder in a file named after
-- the pane: the process the note belongs to, then the folder. A note left by
-- an earlier program in the same pane is told by that first line.
local function agent_folder(block_id, pid)
  local state = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
  local note = io.open(state .. "/claude-code/folder-" .. block_id:gsub("^block:", ""))
  if not note then return nil end
  local owner, folder = note:read("*l"), note:read("*l")
  note:close()
  if tonumber(owner) == pid and folder and folder ~= "" then return folder end
end

local function float(ctx, label, command, env)
  -- The folder of whatever runs in that pane. Left out when Rex does not know
  -- it; the new pane then starts in the home folder.
  local process = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
  local running = process and process.foreground
  local folder = running and (agent_folder(ctx.block_id, running.pid) or running.cwd)
  -- Over the tab that pane is in; left out, Rex uses the tab in front.
  local placed = rex.session.describe_block { block_id = ctx.block_id }
  local made, err = rex.session.new_layer {
    window_id = placed and placed.block and placed.block.window_id,
    bounds = { 0.08, 0.06, 0.84, 0.88 }, -- left, top, width, height, as parts of the tab
    focus = true,
    layout = rex.layout.block {
      flavor = "com.superlogical.terminal.shell",
      label = label,
      options = { command = command, cwd = folder, env = env },
    },
  }
  if not made then error(err, 0) end
end

-- Lazygit; q closes it. lazygit.yml, beside this file, makes its edit key open
-- Neovim in a second pane of the same floating layer.
local lazygit_settings = os.getenv("HOME") .. "/.config/rex/lazygit.yml"

rex.action {
  name = "lazygit",
  title = "Lazygit in a Floating Pane",
  run = function(ctx) float(ctx, "lazygit", { "lazygit", "--use-config-file", lazygit_settings }) end,
}

-- Command+Shift+G was Rex's "Find Previous" while its find bar is open and "Go
-- to Directory" otherwise; both stay in the command palette.
rex.bind("cmd+shift+g", "lazygit")

-- Find a file or folder by name. The pane is a Neovim that starts on its
-- search (NVIM_FILE_PANE=find, see the Neovim settings); the file chosen opens
-- right there, and Esc closes the pane. Neovim's own Control+P runs this too.
-- NVIM_FOLDER_VIEW names the pane the key was pressed in: if a Neovim with a
-- folder view runs there, the search keeps that folder view on the chosen file.
-- Command+P was Rex's "Go to Anything…", which stays in the command palette.
rex.action {
  name = "find_file",
  title = "Find a File or Folder",
  run = function(ctx)
    float(ctx, "find", { "nvim" }, { NVIM_FILE_PANE = "find", NVIM_FOLDER_VIEW = ctx.block_id })
  end,
}

rex.bind("cmd+p", "find_file")

-- Quick question: a searchable list of the keys and commands worth knowing
-- (Rex, Neovim, lazygit, shell aliases). The list is Neovim's quick-help.txt;
-- `qq` at a prompt runs this too.
rex.action {
  name = "quick_help",
  title = "Quick Question: Keys and Commands",
  run = function(ctx) float(ctx, "help", { "nvim" }, { NVIM_FILE_PANE = "help" }) end,
}

-- Command+/ was Rex's "Toggle Sidebar", which stays in the command palette.
rex.bind("cmd+/", "quick_help")
