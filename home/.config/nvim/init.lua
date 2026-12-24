-- Neovim settings. Lives in the dotfiles repo; ~/.config/nvim is a symlink to
-- this folder (etc/symlink_dotfiles.sh links every entry of home/.config).
--
-- Built for reading and reviewing code while coding agents (Claude Code, Amp)
-- do the writing in a terminal pane beside the editor. Press <Space> and wait:
-- which-key lists every shortcut defined here.

vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- Set when this Neovim was started in a floating pane to show one file (see
-- "A file opens floating"). It is then a plain editor that Esc closes.
local is_file_pane = vim.env.NVIM_FILE_PANE ~= nil
-- 'find' or 'help' in place of '1': the pane was opened for that job, not for
-- a file. It starts on the file search or the help list, and closes when that
-- is left without opening anything.
local pane_opened_for = vim.env.NVIM_FILE_PANE

-- ── Add-ons ────────────────────────────────────────────────────────────────

local gh = function(repo) return 'https://github.com/' .. repo end

-- confirm = false: the lockfile next to this file (nvim-pack-lock.json, kept in
-- the dotfiles repo) pins each add-on it lists to an exact revision, so a new
-- machine installs the same code this one runs without stopping to ask. An
-- add-on newly added to the list below is NOT pinned yet: the next start of
-- Neovim fetches its newest revision and writes that into the lockfile.
--
-- A machine that cannot fetch them (offline, no git) must still get a usable
-- editor, and Neovim empties the lockfile when the fetch fails, which would
-- lose every pin. So the lockfile is put back as it was, and the rest of this
-- file is skipped further down.
local lockfile = vim.fn.stdpath('config') .. '/nvim-pack-lock.json'
local pins = vim.fn.filereadable(lockfile) == 1 and vim.fn.readfile(lockfile, 'b') or nil
local addons_ready, addons_error = pcall(vim.pack.add, {
  gh('folke/snacks.nvim'),
  gh('nvim-mini/mini.icons'),
  gh('lewis6991/gitsigns.nvim'),
  gh('sindrets/diffview.nvim'),
  gh('folke/which-key.nvim'),
  gh('coder/claudecode.nvim'),
  gh('neovim/nvim-lspconfig'),
  gh('MeanderingProgrammer/render-markdown.nvim'),
  { src = gh('nvim-treesitter/nvim-treesitter'), version = 'main' },
  gh('nvim-treesitter/nvim-treesitter-context'),
}, { confirm = false })
if not addons_ready and pins then vim.fn.writefile(pins, lockfile, 'b') end

-- ── Editor basics ──────────────────────────────────────────────────────────

vim.o.number = true
vim.o.cursorline = true
vim.o.signcolumn = 'yes' -- fixed gutter, so git and error marks never shift the text
vim.o.scrolloff = 6
vim.o.linebreak = true
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.expandtab = true
vim.o.shiftwidth = 2
vim.o.tabstop = 2
vim.o.undofile = true
vim.o.confirm = true -- ask instead of failing when quitting with unsaved changes
vim.o.updatetime = 250 -- how soon CursorHold fires; the reload below rides on it
vim.o.clipboard = 'unnamedplus' -- yank and paste use the system clipboard

-- The terminal's own background shows through, so the editor matches whatever
-- theme the terminal runs and follows it between light and dark.
local function use_terminal_background()
  for _, group in ipairs({ 'Normal', 'NormalNC' }) do
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    hl.bg, hl.ctermbg = nil, nil
    vim.api.nvim_set_hl(0, group, hl)
  end
end
vim.api.nvim_create_autocmd('ColorScheme', { callback = use_terminal_background })
-- 'background' flips when the terminal reports light or dark; the default
-- colours are re-applied then without firing ColorScheme.
vim.api.nvim_create_autocmd('OptionSet', { pattern = 'background', callback = use_terminal_background })
use_terminal_background()

-- Everything below needs the add-ons. Without them this is plain Neovim with
-- the options above, which is still a working editor.
if not addons_ready then
  vim.schedule(function()
    vim.notify(
      'The add-ons could not be installed, so this is plain Neovim for now. Start it again when online.\n'
        .. tostring(addons_error):sub(1, 300),
      vim.log.levels.WARN
    )
  end)
  return
end

-- ── Folder view, finding files, searching text ─────────────────────────────

require('mini.icons').setup()
-- diffview only knows nvim-web-devicons; this lets it use mini.icons instead.
require('mini.icons').mock_nvim_web_devicons()

-- Markdown reads as a formatted page (headings, tables, lists, code blocks)
-- in place of its raw marks. The line the cursor is on shows its raw text while
-- typing, so the file is still edited as usual. <leader>m switches it off and on.
require('render-markdown').setup({})

-- ── Reading code ───────────────────────────────────────────────────────────

-- Code is coloured from a real parse of each language, so a function, a type,
-- a parameter and a string each read differently and TSX is handled properly.
-- Neovim ships parsers for Lua, Markdown and its own files only; these are the
-- rest. A missing one is built once, in the background, which needs the
-- tree-sitter command (install/install.sh installs it). The second call rebuilds
-- any parser the add-on's pinned list has moved on from. Both only compare
-- files on disk when nothing is out of date, and floating panes skip them so a
-- pane never starts a build.
local languages = {
  'typescript', 'tsx', 'javascript', 'jsdoc', 'json', 'css', 'html', 'sql',
  'bash', 'zsh', 'yaml', 'toml', 'python', 'diff', 'gitcommit', 'dockerfile',
}
if not is_file_pane and vim.fn.executable('tree-sitter') == 1 then
  require('nvim-treesitter').install(languages)
  require('nvim-treesitter').update()
end
vim.api.nvim_create_autocmd('FileType', {
  -- Scheduled, so the text shows first and its colour follows: the first file
  -- of a language costs over a tenth of a second, and in a floating pane every
  -- file is the first. Fails, quietly, for a kind of file that has no parser.
  callback = function(ev)
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(ev.buf) then pcall(vim.treesitter.start, ev.buf) end
    end)
  end,
})

-- The function or class the cursor is inside stays pinned to the top of the
-- window once its first line has scrolled away.
require('treesitter-context').setup({ max_lines = 3 })

-- The folder view is the home screen: it fills the whole window. A file opens
-- in a floating window on top of it, and Esc closes
-- that window again, asking first when there are unsaved changes.
local Snacks = require('snacks')
local find_files_and_folders -- defined with the other searches, below
Snacks.setup({
  bigfile = { enabled = true },
  input = { enabled = true },
  notifier = { enabled = true },
  -- Faint lines for nesting, with the block the cursor is in picked out.
  indent = { enabled = true, animate = { enabled = false } },
  -- Every other use of the name under the cursor lights up. The language
  -- server supplies them, so this works in TypeScript and JavaScript files.
  words = { enabled = true },
  explorer = { enabled = true }, -- also opens for `nvim .`
  picker = {
    enabled = true,
    sources = {
      explorer = {
        hidden = true, -- dot-folders are shown: agent worktrees and settings live in them
        layout = {
          preview = false,
          fullscreen = true,
          layout = {
            backdrop = false,
            -- Low, so that everything else (the file window, the searches)
            -- opens on top of the folder view without being told to.
            zindex = 10,
            border = 'none',
            box = 'vertical',
            { win = 'input', height = 1, border = true, title = '{title} {live} {flags}', title_pos = 'center' },
            { win = 'list', border = 'none' },
          },
        },
        actions = {
          stay = function() end,
          quit_neovim = function() vim.cmd('confirm qall') end,
          find_anything = function() find_files_and_folders() end,
        },
        win = {
          -- Esc would close the folder view, and with it the home screen; it is
          -- pressed out of habit after closing a file, so here it does nothing.
          -- q leaves Neovim, since there is nothing behind the folder view.
          -- Control+P is named here because the list keeps that key for
          -- "one row up" otherwise.
          list = { keys = { ['<Esc>'] = 'stay', ['q'] = 'quit_neovim', ['<c-p>'] = 'find_anything' } },
          input = {
            keys = {
              ['<Esc>'] = { 'focus_list', mode = { 'n', 'i' } },
              ['<c-p>'] = { 'find_anything', mode = { 'n', 'i' } },
            },
          },
        },
        -- :q in the folder view closes it, and nothing useful is behind it.
        on_close = function()
          vim.schedule(function()
            if vim.v.exiting == vim.NIL and not Snacks.picker.get({ source = 'explorer' })[1] then
              vim.cmd('confirm qall')
            end
          end)
        end,
      },
      files = { hidden = true },
      grep = { hidden = true },
    },
  },
})

local map = function(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { desc = desc, silent = true }) end

local function folder_view_picker() return Snacks.picker.get({ source = 'explorer' })[1] end

-- ── The floating file window ───────────────────────────────────────────────

local file_win ---@type integer? the floating window, while one is open

local function file_win_open() return file_win ~= nil and vim.api.nvim_win_is_valid(file_win) end

local function file_win_title(buf)
  return (' %s '):format(vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ':~:.'))
end

local function file_win_geometry()
  local width = math.floor(vim.o.columns * 0.9)
  local height = math.floor((vim.o.lines - 2) * 0.9)
  return {
    relative = 'editor',
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.max(math.floor((vim.o.lines - height) / 2) - 1, 0),
  }
end

local function focus_folder_view()
  local explorer = folder_view_picker()
  if explorer then explorer:focus('list') end
end

-- Runs `after` once `buf` has nothing unsaved: at once if it is clean, else
-- after the reader picks Save or Don't save. "Keep editing" runs `kept`, if
-- given, and nothing else.
local function settle_unsaved(buf, after, kept)
  if not vim.api.nvim_buf_is_valid(buf) or not vim.bo[buf].modified then return after() end
  local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ':~:.')
  if name == '' then name = 'this untitled page' end
  vim.ui.select({ 'Save', "Don't save", 'Keep editing' }, { prompt = ('Save changes to %s?'):format(name) }, function(choice)
    if choice == 'Save' then
      local ok, err = pcall(vim.api.nvim_buf_call, buf, function() vim.cmd('silent write') end)
      if not ok then return vim.notify(tostring(err), vim.log.levels.ERROR) end
      after()
    elseif choice == "Don't save" then
      -- Back to what is on disk. A page that was never given a name has
      -- nothing on disk to go back to: its text is simply let go.
      pcall(vim.api.nvim_buf_call, buf, function() vim.cmd('silent edit!') end)
      if vim.api.nvim_buf_is_valid(buf) then vim.bo[buf].modified = false end
      after()
    elseif kept then
      kept()
    end
  end)
end

local function close_file_win(after)
  if not file_win_open() then return after and after() end
  local win = file_win
  settle_unsaved(vim.api.nvim_win_get_buf(win), function()
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
    file_win = nil
    if after then after() else focus_folder_view() end
  end)
end

local function show_in_file_win(buf, cursor)
  if file_win_open() then
    vim.api.nvim_win_set_buf(file_win, buf)
  else
    local config = file_win_geometry()
    config.border = 'rounded'
    config.title = file_win_title(buf)
    config.title_pos = 'center'
    config.footer = ' Esc closes '
    config.footer_pos = 'right'
    config.zindex = 20 -- above the folder view (10), below the searches (50 and up)
    file_win = vim.api.nvim_open_win(buf, true, config)
    -- A new window copies its options from the one it was opened from, and that
    -- was the folder view (no numbers, no gutter): put each back to its default.
    for name, info in pairs(vim.api.nvim_get_all_options_info()) do
      if info.scope == 'win' then
        pcall(function() vim.wo[file_win][name] = vim.go[name] end)
      end
    end
  end
  vim.api.nvim_set_current_win(file_win)
  if cursor then pcall(vim.api.nvim_win_set_cursor, file_win, cursor) end
end

-- In Rex the file floats in a pane of Rex itself, over the whole tab: a second
-- Neovim that shows just that file and closes on Esc. Any other terminal has no
-- such pane, so there the file floats in a window inside this Neovim (above).
local rex_panes = vim.env.REX_BLOCK ~= nil and vim.fn.executable('rex') == 1 and not is_file_pane

local function rex_call(args, on_done)
  vim.system(vim.list_extend({ 'rex' }, args), { text = true }, vim.schedule_wrap(function(result)
    local ok, answer = pcall(vim.json.decode, result.stdout or '')
    on_done(result.code == 0 and ok and answer or nil, vim.trim(result.stderr or ''))
  end))
end

-- Runs `command` in a new floating pane, in front of any already open. The
-- pane closes when the program ends. `give_up(why)` runs if Rex refuses.
local function rex_float(label, command, give_up)
  -- Which tab this Neovim is in is asked each time: its pane can be moved to
  -- another tab. Leaving the tab out would save this command (about 27 ms),
  -- but Rex then uses whichever tab is in front, and a pane opened by a Neovim
  -- that is not in front would land on top of unrelated work.
  rex_call({ 'whoami', '--json' }, function(me, why)
    if not (me and me.window_id) then return give_up(why) end
    local request = {
      window_id = me.window_id,
      bounds = { 0.08, 0.06, 0.84, 0.88 }, -- left, top, width, height, as parts of the tab
      focus = true,
      layout = {
        block = {
          flavor = 'com.superlogical.terminal.shell',
          label = label,
          options = {
            shell = 'none', -- the program directly: going through a login shell adds a visible wait
            command = command,
            cwd = vim.fn.getcwd(),
            -- PATH is handed over because no shell runs to set it up.
            env = { NVIM_FILE_PANE = '1', NVIM_FOLDER_VIEW = vim.env.REX_BLOCK, PATH = vim.env.PATH },
          },
        },
      },
    }
    rex_call({ 'api', 'call', '-s', vim.env.REX_BLOCK, 'session.new_layer', vim.json.encode(request) }, function(made, error)
      if not made then give_up(error) end
    end)
  end)
end

-- Puts the folder view's cursor on a file. Only for a file inside the folder
-- it shows: asked to point at one outside (a library, ~/.zshrc), the add-on
-- would move the whole view up to a folder that holds both.
local function point_folder_view_at(path)
  local explorer = folder_view_picker()
  if not explorer then return end
  local root = vim.fs.normalize(explorer:cwd())
  if vim.startswith(vim.fs.normalize(path), root .. '/') then Snacks.explorer.reveal({ file = path }) end
end

local function open_in_rex_pane(path, cursor)
  local nvim = { vim.v.progpath, ('+call cursor(%d,%d)'):format(cursor[1], cursor[2] + 1), '--', path }
  rex_float(vim.fn.fnamemodify(path, ':t'), nvim, function(why)
    vim.notify('Rex did not open a floating pane (' .. why .. '); opening the file here.', vim.log.levels.WARN)
    show_in_file_win(vim.fn.bufadd(path), cursor)
  end)
  -- What to come back to when the pane closes: the folder list, on this file.
  -- (A search leaves the cursor in the hidden window otherwise.) A file with
  -- unsaved edits still floating here keeps the cursor instead: it is on top.
  point_folder_view_at(path)
  if file_win_open() then
    vim.api.nvim_set_current_win(file_win)
  else
    focus_folder_view()
  end
end

-- Everything that opens a file (Enter in the folder view, Command+P, a search
-- result) puts it in the ordinary window that lies hidden under the folder
-- view. One rule lifts it from there into the floating pane or window, so no
-- opener needs to know where files float.
local parked = vim.api.nvim_create_buf(false, true) -- what the hidden window shows instead
-- The add-on only sends a file to a window it takes for an editor window, and
-- an empty scratch page does not look like one. Without this mark, a file
-- opened with :e while the folder view has the cursor would replace the folder
-- view itself.
vim.b[parked].snacks_main = true

local function lift_into_file_win(win)
  local explorer = folder_view_picker()
  if not explorer or not vim.api.nvim_win_is_valid(win) or win == file_win then return end
  -- Only the tab the folder view covers: a review or a Claude proposal opens
  -- in a tab of its own and keeps its ordinary side-by-side windows.
  local covered_tab = vim.api.nvim_win_get_tabpage(explorer.list.win.win)
  if vim.api.nvim_win_get_tabpage(win) ~= covered_tab then return end
  if vim.api.nvim_win_get_config(win).relative ~= '' or vim.w[win].snacks_layout or vim.wo[win].diff then return end
  local buf = vim.api.nvim_win_get_buf(win)
  local kind = vim.bo[buf].buftype
  if kind == 'help' or kind == 'quickfix' then
    -- A help page or a list of results opens as an ordinary split, which here
    -- would be underneath the folder view with the cursor in it. It gets a tab
    -- of its own, as a review does; closing it comes back here.
    vim.api.nvim_set_current_win(win)
    return vim.cmd('wincmd T')
  end
  if kind ~= '' or vim.api.nvim_buf_get_name(buf) == '' then return end
  local cursor = vim.api.nvim_win_get_cursor(win)
  vim.api.nvim_win_set_buf(win, parked)
  -- The pane's Neovim opens the saved copy, so a file goes there only if this
  -- Neovim can let go of it: no edits made here, and no other window showing
  -- it (a review or a Claude proposal in another tab shows the file itself).
  if rex_panes and not vim.bo[buf].modified and #vim.fn.win_findbuf(buf) == 0 then
    local path = vim.api.nvim_buf_get_name(buf)
    -- Let go of the file first, or the pane's Neovim finds it already open.
    vim.api.nvim_buf_delete(buf, {})
    return open_in_rex_pane(path, cursor)
  end
  local showing = file_win_open() and vim.api.nvim_win_get_buf(file_win) or nil
  if showing and showing ~= buf then
    settle_unsaved(showing, function() show_in_file_win(buf, cursor) end, function()
      -- Keep editing: back to the file that is still on screen.
      if file_win_open() then vim.api.nvim_set_current_win(file_win) end
    end)
  else
    show_in_file_win(buf, cursor)
  end
end

vim.api.nvim_create_autocmd('BufWinEnter', {
  callback = function()
    local win = vim.api.nvim_get_current_win()
    -- Scheduled: the opener has not placed the cursor yet when this fires.
    vim.schedule(function() lift_into_file_win(win) end)
  end,
})

-- The hidden window never keeps the cursor: keys typed there would do nothing
-- anyone can see. Closing a help page or a review's tab lands in it, as the
-- window that was current before; the cursor goes on to whatever is on top.
vim.api.nvim_create_autocmd({ 'WinEnter', 'TabEnter' }, {
  callback = function()
    vim.schedule(function()
      local explorer = folder_view_picker()
      local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
      if not explorer or vim.api.nvim_win_get_config(win).relative ~= '' then return end
      if vim.api.nvim_win_get_tabpage(win) ~= vim.api.nvim_win_get_tabpage(explorer.list.win.win) then return end
      -- The hidden window holds the page put there for it, or the empty page
      -- Neovim started with. A file on its way to being lifted is left alone.
      local empty = vim.bo[buf].buftype == '' and vim.api.nvim_buf_get_name(buf) == ''
      if buf ~= parked and not empty then return end
      if file_win_open() then
        vim.api.nvim_set_current_win(file_win)
      else
        focus_folder_view()
      end
    end)
  end,
})

vim.api.nvim_create_autocmd('BufEnter', {
  callback = function(ev)
    if file_win_open() and vim.api.nvim_get_current_win() == file_win then
      pcall(vim.api.nvim_win_set_config, file_win, { title = file_win_title(ev.buf), title_pos = 'center' })
    end
  end,
})

vim.api.nvim_create_autocmd('WinClosed', {
  callback = function(ev)
    if tonumber(ev.match) ~= file_win then return end
    file_win = nil -- closed some other way (:q): the folder view takes over again
    vim.schedule(focus_folder_view)
  end,
})

vim.api.nvim_create_autocmd('VimResized', {
  callback = function()
    if file_win_open() then pcall(vim.api.nvim_win_set_config, file_win, file_win_geometry()) end
  end,
})

-- Quits, asking first only about pages of the reader's own with unsaved text,
-- named or not. A plain "ask first" quit also asks about a search's preview,
-- an unlisted page still closing at that moment, and so offers to save
-- "Untitled".
local function quit_pane()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].modified and vim.bo[buf].buftype == '' and vim.bo[buf].buflisted then
      return vim.cmd('confirm qall')
    end
  end
  vim.cmd('qall!')
end

local function close_file_pane()
  settle_unsaved(vim.api.nvim_get_current_buf(), quit_pane)
end

map('n', '<Esc>', function()
  if file_win_open() and vim.api.nvim_get_current_win() == file_win then return close_file_win() end
  if is_file_pane then return close_file_pane() end
  vim.cmd('nohlsearch')
end, 'Close the file')

local function folder_view()
  if file_win_open() then return close_file_win() end
  if folder_view_picker() then return focus_folder_view() end
  if is_file_pane then return close_file_pane() end
  -- Started as `nvim FILE`: the file is in the ordinary window the folder view
  -- is about to cover. It is put aside (still open, edits kept) so that Enter
  -- on it in the folder view brings it back in the floating window.
  local win = vim.api.nvim_get_current_win()
  Snacks.explorer()
  if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == '' then
    vim.api.nvim_win_set_buf(win, parked)
  end
end

map('n', '<leader>e', folder_view, 'Back to the folder view')

map('n', '<leader><space>', function() Snacks.picker.smart() end, 'Find a file')
map('n', '<leader>f', function() Snacks.picker.files() end, 'Find a file (by name only)')

local function show_in_folder_view(path)
  local function reveal()
    local explorer = folder_view_picker()
    if not explorer then return end
    local item = explorer:current()
    if not (item and item.file == path) then Snacks.explorer.reveal({ file = path }) end
    explorer:focus('list')
  end
  close_file_win(function()
    if folder_view_picker() then return reveal() end
    -- A folder view that has only just opened moves to the file being edited,
    -- and again once git status arrives; either would undo the jump, so it is
    -- re-applied a few times while the view settles.
    Snacks.explorer({
      on_show = function()
        for _, ms in ipairs({ 0, 200, 500, 1000 }) do
          vim.defer_fn(reveal, ms)
        end
      end,
    })
  end)
end

-- A floating pane is a Neovim of its own, so the folder view cannot see what
-- is opened there. The Neovim with the folder view therefore listens at an
-- address named after its Rex pane, and a floating pane, which is told that
-- pane's name when it starts (NVIM_FOLDER_VIEW), reports each file it opens.
local function folder_view_address(rex_pane)
  return ('%s/folder-view-%s.sock'):format(vim.fn.stdpath('state'), rex_pane:gsub('^block:', ''))
end

-- From a floating pane: runs `call(args...)` in the Neovim of the pane this
-- one was opened from; true when one was listening there. The message is sent
-- without waiting for an answer, so a Neovim that is paused (Ctrl-Z) cannot
-- freeze this one. The connection is kept: code help below uses it constantly.
local parent_channel
local function tell_parent(call, args)
  if not (is_file_pane and vim.env.NVIM_FOLDER_VIEW) then return false end
  local address = folder_view_address(vim.env.NVIM_FOLDER_VIEW)
  for _ = 1, 2 do
    if not parent_channel then
      if not vim.uv.fs_stat(address) then return false end -- nothing listens for that pane
      local connected, channel = pcall(vim.fn.sockconnect, 'pipe', address, { rpc = true })
      if not connected or channel == 0 then return false end
      parent_channel = channel
    end
    if pcall(vim.rpcnotify, parent_channel, 'nvim_exec_lua', call .. '(...)', args) then return true end
    parent_channel = nil -- that Neovim went away; another may have started in its pane
  end
  return false
end

local function tell_folder_view(path) return tell_parent('ShowInFolderView', { path }) end

-- Called by a floating pane: a file is only pointed at in the folder view, a
-- folder is gone to. A floating pane that is told passes it on to the pane it
-- was itself opened from (a search opened with Command+P from a file pane).
function _G.ShowInFolderView(path)
  if is_file_pane then return tell_folder_view(path) end
  if vim.fn.isdirectory(path) == 1 then return show_in_folder_view(path) end
  point_folder_view_at(path)
end

if vim.env.REX_BLOCK then
  local address = folder_view_address(vim.env.REX_BLOCK)
  if not pcall(vim.fn.serverstart, address) then
    -- Either the address outlived a Neovim that did not exit cleanly, or
    -- another Neovim is running in this same pane (this one was started from
    -- its shell or as its editor). Only a dead address is taken over.
    local answered, channel = pcall(vim.fn.sockconnect, 'pipe', address, { rpc = true })
    if answered and channel ~= 0 then
      vim.fn.chanclose(channel)
    else
      vim.fn.delete(address)
      pcall(vim.fn.serverstart, address)
    end
  end
end

if is_file_pane then
  vim.api.nvim_create_autocmd('BufEnter', {
    callback = function(ev)
      local path = vim.api.nvim_buf_get_name(ev.buf)
      if vim.bo[ev.buf].buftype == '' and path ~= '' then tell_folder_view(path) end
    end,
  })
end

-- Every file and folder whose path matches what you type. Enter opens a file.
-- On a folder it goes to that folder in the folder view: the one this pane
-- was opened from if there is one, else one of its own. `on_cancel` runs when
-- the search is left without a choice.
local function search_files_and_folders(on_cancel)
  local chose = false
  local search = {
    title = 'Files and folders',
    confirm = function(picker, item)
      if not item then return end
      chose = true
      if item.dir then
        local path = Snacks.picker.util.path(item)
        picker:close()
        vim.schedule(function()
          -- A moment for the message to leave before this pane closes.
          if tell_folder_view(path) then return vim.defer_fn(quit_pane, 150) end
          show_in_folder_view(path)
        end)
      else
        picker:action('jump')
      end
    end,
    on_close = function()
      if on_cancel and not chose then vim.schedule(on_cancel) end
    end,
  }
  -- Folders come from fd; the picker's other back-ends list files only.
  if vim.fn.executable('fd') == 1 then
    search.cmd = 'fd'
    search.args = { '--type', 'd' } -- on top of the files and links fd is already asked for
    search.transform = function(item)
      if item.file:sub(-1) == '/' then item.dir = true end -- fd marks folders with a trailing slash
    end
  end
  Snacks.picker.files(search)
end

-- In Rex the search is Rex's own "find_file" (Command+P there, from any pane):
-- a floating pane holding the search, where the chosen file then opens. This
-- key asks Rex for that same pane, so the search is one thing everywhere.
function find_files_and_folders()
  if not rex_panes then return search_files_and_folders() end
  vim.system({ 'rex', 'do', 'find_file', '-b', vim.env.REX_BLOCK }, {}, vim.schedule_wrap(function(result)
    if result.code ~= 0 then search_files_and_folders() end -- no such action in this Rex's settings
  end))
end

-- Command+P is for terminals that pass Command keys through to the program;
-- Control+P works in all of them.
map({ 'n', 'i', 'x' }, '<D-p>', find_files_and_folders, 'Find a file or folder')
map({ 'n', 'x' }, '<C-p>', find_files_and_folders, 'Find a file or folder')

-- Quick question: one searchable list of the keys and commands worth knowing,
-- across Rex, Neovim, lazygit and the shell. The rows are in quick-help.txt
-- beside this file; shell aliases are read from the shell itself, so that part
-- cannot go stale. Rex opens it in a floating pane (Command+/; `qq` at a
-- prompt). `on_close` runs when the list is left. Either source may be
-- missing (no list file, no zsh): the list then shows what the other gives.
local function quick_help(on_close)
  local rows = {}
  local function add(area, keys, what)
    rows[#rows + 1] = { area = area, keys = keys, what = what, text = ('%s %s %s'):format(area, keys, what) }
  end
  local found, lines = pcall(vim.fn.readfile, vim.fn.stdpath('config') .. '/quick-help.txt')
  for _, line in ipairs(found and lines or {}) do
    local area, keys, what = line:match('^([^#|][^|]-)%s*|%s*(.-)%s*|%s*(.-)%s*$')
    if area then add(area, keys, what) end
  end
  local function column(text, width) return text .. (' '):rep(math.max(width - vim.fn.strdisplaywidth(text), 1)) end
  local picker = Snacks.picker.pick({
    title = 'Quick question (type to search, Esc closes)',
    finder = function() return rows end, -- read again when the aliases arrive, below
    format = function(row)
      return { { column(row.area, 16), 'Comment' }, { column(row.keys, 28), 'Special' }, { row.what } }
    end,
    layout = {
      preview = false,
      fullscreen = true,
      layout = {
        box = 'vertical',
        border = 'none',
        { win = 'input', height = 1, border = true, title = '{title}', title_pos = 'center' },
        { win = 'list', border = 'none' },
      },
    },
    confirm = function(list) list:close() end, -- there is nothing to open: a row is the answer
    on_close = function()
      if on_close then vim.schedule(on_close) end
    end,
  })
  -- The aliases come from an interactive shell, because that is the one that
  -- defines them. It takes about half a second to start, so the list is shown
  -- first and the aliases join it when the shell answers.
  pcall(vim.system, { 'zsh', '-ic', 'alias' }, { text = true }, vim.schedule_wrap(function(shell)
    for line in (shell.stdout or ''):gmatch('[^\n]+') do
      local name, command = line:match('^([^=%s]+)=(.+)$')
      if name then add('Alias', name, (command:gsub("^'(.*)'$", '%1'))) end
    end
    if not picker.closed then picker:find() end
  end))
end

map('n', '<leader>q', quick_help, 'Quick question: keys and commands')

-- Where a Neovim with no file named starts. A pane opened for one job starts
-- on that job and closes when it is left; anything else starts on the folder
-- view, as `nvim .` does.
vim.api.nvim_create_autocmd('VimEnter', {
  callback = function()
    -- Scheduled: opened while Neovim is still starting, the search box is not
    -- ready for typing and swallows the first letter.
    if pane_opened_for == 'find' then
      vim.schedule(function() search_files_and_folders(quit_pane) end)
    elseif pane_opened_for == 'help' then
      vim.schedule(function() quick_help(quit_pane) end)
    elseif vim.fn.argc() == 0 and not folder_view_picker() then
      Snacks.explorer()
    end
  end,
})
map('n', '<leader>/', function() Snacks.picker.grep() end, 'Search text in the project')
map({ 'n', 'x' }, '<leader>*', function() Snacks.picker.grep_word() end, 'Search for the word or selection')
map('n', '<leader>b', function() Snacks.picker.buffers() end, 'Open files')
map('n', '<leader>m', '<cmd>RenderMarkdown toggle<cr>', 'Markdown: formatted page or raw text')
-- The language server's list is the fuller one; the parse covers every other
-- kind of file. Constants and variables are listed too: in TypeScript most
-- functions are written as one (`export const save = () => …`).
local outline_kinds = {
  'Class', 'Constructor', 'Enum', 'Function', 'Interface', 'Method', 'Module',
  'Namespace', 'Struct', 'Trait', 'Constant', 'Variable',
}
map('n', '<leader>o', function()
  if #vim.lsp.get_clients({ bufnr = 0, method = 'textDocument/documentSymbol' }) > 0 then
    Snacks.picker.lsp_symbols({ filter = { default = outline_kinds } })
  else
    Snacks.picker.treesitter()
  end
end, 'Outline: functions, classes and types in this file')
map('n', '<leader>r', function() Snacks.picker.recent() end, 'Recent files')
map('n', '<leader>?', function() Snacks.picker.keymaps() end, 'All shortcuts')

-- ── Git: what changed, and reviewing it ────────────────────────────────────

require('gitsigns').setup({
  on_attach = function(buf)
    local gs = require('gitsigns')
    local bmap = function(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc }) end
    bmap('n', ']h', function() gs.nav_hunk('next') end, 'Next change')
    bmap('n', '[h', function() gs.nav_hunk('prev') end, 'Previous change')
    bmap('n', '<leader>hp', gs.preview_hunk_inline, 'Show this change in place')
    bmap('n', '<leader>hr', gs.reset_hunk, 'Undo this change')
    bmap('n', '<leader>hs', gs.stage_hunk, 'Stage this change')
    bmap('n', '<leader>hb', function() gs.blame_line({ full = true }) end, 'Who last changed this line')
  end,
})

require('diffview').setup({})

map('n', '<leader>gs', function() Snacks.picker.git_status() end, 'Changed files')
map('n', '<leader>gd', '<cmd>DiffviewOpen<cr>', 'Review all uncommitted changes')
map('n', '<leader>gm', '<cmd>DiffviewOpen main<cr>', 'Review everything that differs from main')
map('n', '<leader>gh', '<cmd>DiffviewFileHistory %<cr>', 'History of this file')
map('n', '<leader>gq', '<cmd>DiffviewClose<cr>', 'Close the review')
map('n', '<leader>gl', function() Snacks.picker.git_log() end, 'Commit log')

-- ── Working beside agents ──────────────────────────────────────────────────

-- 1. Files an agent rewrites reload by themselves.
--    'autoread' alone only notices on a few events (regaining focus, mostly), so
--    you can sit reading a stale copy. A watcher on the project folder reloads
--    as soon as the agent writes. A buffer with unsaved edits is never touched:
--    Neovim's own warning appears instead when you return to it or save it.
vim.o.autoread = true

local function reload_unmodified()
  if vim.fn.mode() == 'c' or vim.fn.getcmdwintype() ~= '' then return end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_loaded(buf)
      and vim.bo[buf].buftype == ''
      and not vim.bo[buf].modified
      and vim.api.nvim_buf_get_name(buf) ~= ''
    then
      pcall(vim.cmd.checktime, buf)
    end
  end
end

-- diffview's file list does not notice edits made outside Neovim; nudge it.
local function refresh_review()
  if not package.loaded['diffview.lib'] then return end
  local view = require('diffview.lib').get_current_view()
  if view and view.update_files then view:update_files() end
end

-- Set further down, where Neovim moves between projects: an agent can also
-- remove the very folder this Neovim is working in.
local leave_removed_folder = function() end

local function on_outside_change()
  leave_removed_folder()
  reload_unmodified()
  refresh_review()
end

vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter', 'CursorHold', 'TermLeave' }, {
  callback = on_outside_change,
})

local watcher
local debounce = assert(vim.uv.new_timer())

local function watch_project()
  if watcher then
    watcher:stop()
    watcher:close()
    watcher = nil
  end
  -- Only inside a git project: a recursive watch on $HOME or / would be huge.
  local here = vim.uv.cwd() -- nil in a folder that has been removed
  local root = here and vim.fs.root(here, '.git')
  if not root then return end
  watcher = assert(vim.uv.new_fs_event())
  watcher:start(root, { recursive = true }, function(err, path)
    if err or not path then return end
    if path:find('node_modules/', 1, true) then return end
    -- Git rewrites its index even for read-only commands such as the status
    -- check the review screen runs, so reacting to .git would loop. A new
    -- commit is the one change in there worth a refresh.
    if path:find('^%.git/') and path ~= '.git/logs/HEAD' then return end
    -- At once, not after the wait below: the folder view checks its folder
    -- 100 ms after a change and fails on one that is no longer there.
    if not vim.uv.cwd() then return vim.schedule(leave_removed_folder) end
    -- One refresh per 150 ms of changes. The wait is not restarted by each
    -- event: a dev server or test run that keeps writing would then put the
    -- refresh off for as long as it runs.
    if debounce:is_active() then return end
    debounce:start(150, 0, vim.schedule_wrap(on_outside_change))
  end)
end

watch_project()
vim.api.nvim_create_autocmd('DirChanged', { callback = watch_project })

-- 2. Copy a reference an agent can act on: the file's path and line numbers,
--    with the selected code. Paste it into Claude, Amp or anything else.
local function copy_reference()
  local path = vim.fn.expand('%:.')
  if path == '' then return end
  local mode = vim.fn.mode()
  local text, label
  if mode == 'v' or mode == 'V' or mode == '\22' then
    local first, last = vim.fn.line('v'), vim.fn.line('.')
    if first > last then first, last = last, first end
    label = first == last and ('%s:%d'):format(path, first) or ('%s:%d-%d'):format(path, first, last)
    local lines = vim.api.nvim_buf_get_lines(0, first - 1, last, false)
    text = ('%s\n```%s\n%s\n```\n'):format(label, vim.bo.filetype, table.concat(lines, '\n'))
    vim.api.nvim_feedkeys(vim.keycode('<Esc>'), 'nx', false)
  else
    label = ('%s:%d'):format(path, vim.fn.line('.'))
    text = label
  end
  vim.fn.setreg('+', text)
  vim.notify('Copied ' .. label)
end

map({ 'n', 'x' }, '<leader>y', copy_reference, 'Copy path and lines (with the selected code)')

-- 3. Claude Code: it sees the open file and the selection, and each edit it
--    proposes opens here side by side before it is made (:w accepts, :q
--    rejects). Without this, edits are still visible, but only after the fact.
--    Two ways to connect:
--      • <leader>ac opens a Claude in a terminal pane beside Neovim (in Rex or
--        Ghostty), already connected. Quitting Neovim closes that pane.
--      • A Claude that is already running connects with its /ide command.
--    Amp has no editor add-on (its own was discontinued); the reload, review
--    and copy-reference pieces above are what serve it.
--    A proposal opens in a tab of its own: in this tab it would land under the
--    folder view, which covers the whole window.
--    A file's floating pane does not offer itself to Claude: the Neovim with
--    the folder view is the one Claude connects to and shows proposals in.
require('claudecode').setup({
  log_level = 'warn',
  auto_start = not is_file_pane,
  diff_opts = { open_in_new_tab = true },
})

map('n', '<leader>ac', '<cmd>ClaudeCode<cr>', 'Claude pane beside the editor')
map('n', '<leader>af', '<cmd>ClaudeCodeFocus<cr>', 'Jump to the Claude pane')
map('x', '<leader>as', '<cmd>ClaudeCodeSend<cr>', 'Send the selection to Claude')
map('n', '<leader>ab', '<cmd>ClaudeCodeAdd %<cr>', 'Give Claude this file')
map('n', '<leader>aa', '<cmd>ClaudeCodeDiffAccept<cr>', "Accept Claude's change")
map('n', '<leader>ad', '<cmd>ClaudeCodeDiffDeny<cr>', "Reject Claude's change")

-- ── Code help (TypeScript / JavaScript) ────────────────────────────────────

vim.diagnostic.config({ virtual_text = true }) -- errors shown at the end of their line

-- The helper (the language server) reads the whole project and takes about
-- 3 GB in a large one. A floating pane is a Neovim of its own, so a helper per
-- pane would cost that again for every file open. Instead there is ONE, owned
-- by the Neovim the panes were opened from, and it starts only once a pane
-- opens a TypeScript or JavaScript file. A pane has a stand-in in its place,
-- which Neovim treats as a helper and which passes each question along; so
-- K, gd, grr, the outline and the same-name highlight work there unchanged.
-- The answers are about the file as last saved. What needs the unsaved text
-- (completion while typing) is not offered in a pane, and a pane with no
-- Neovim behind it (lazygit's editor, a search opened from a shell) has no
-- code help at all.

-- In the owning Neovim:
local helper_installed = vim.fn.executable('typescript-language-server') == 1
local help_panes = {} -- a pane's address → the connection to it
local help_readers = {} -- a file → the addresses of the panes showing it

local function tell_pane(address, call, args)
  for _ = 1, 2 do
    if not help_panes[address] then
      local connected, channel = pcall(vim.fn.sockconnect, 'pipe', address, { rpc = true })
      if not connected or channel == 0 then break end
      help_panes[address] = channel
    end
    if pcall(vim.rpcnotify, help_panes[address], 'nvim_exec_lua', call .. '(...)', args) then return end
    help_panes[address] = nil
  end
  for _, readers in pairs(help_readers) do readers[address] = nil end -- that pane has closed
end

-- Reads the file in, unseen, which is what starts the helper on it.
local function load_for_help(file, address)
  help_readers[file] = help_readers[file] or {}
  help_readers[file][address] = true
  local buf = vim.fn.bufadd(file)
  if not vim.api.nvim_buf_is_loaded(buf) then
    -- The pane has the file open: without these two Neovim stops to ask about that.
    vim.bo[buf].swapfile = false
    local shortmess = vim.o.shortmess
    vim.o.shortmess = shortmess .. 'A'
    pcall(vim.fn.bufload, buf)
    vim.o.shortmess = shortmess
  end
  return buf
end

-- Both are called by a pane. A pane that is itself asked (a search opened from
-- it with Command+P) passes it on to the Neovim it was opened from.
function _G.CodeHelpWake(file, address)
  if is_file_pane then return tell_parent('CodeHelpWake', { file, address }) end
  if helper_installed then load_for_help(file, address) end
end

function _G.CodeHelpAsk(address, id, file, method, params)
  if is_file_pane then return tell_parent('CodeHelpAsk', { address, id, file, method, params }) end
  -- With no helper on this machine the pane is told so at once: waiting for
  -- one to start would hold every K and gd there for seconds.
  if not helper_installed then return tell_pane(address, 'CodeHelpAnswer', { id, vim.NIL, vim.NIL }) end
  local buf, waited = load_for_help(file, address), 0
  local function ask()
    local helper = vim.lsp.get_clients({ bufnr = buf, name = 'ts_ls' })[1]
    if helper and helper.initialized then
      return helper:request(method, params, function(failure, answer)
        tell_pane(address, 'CodeHelpAnswer', { id, failure or vim.NIL, answer == nil and vim.NIL or answer })
      end, buf)
    end
    waited = waited + 1
    -- No helper after five seconds: it could not start for this file.
    if waited > 50 then return tell_pane(address, 'CodeHelpAnswer', { id, vim.NIL, vim.NIL }) end
    vim.defer_fn(ask, 100)
  end
  ask()
end

-- In a pane:
local help_waiting, help_last, help_marks = {}, 0, nil

function _G.CodeHelpAnswer(id, failure, answer)
  local answered = help_waiting[id]
  help_waiting[id] = nil
  if answered then answered(failure ~= vim.NIL and failure or nil, answer ~= vim.NIL and answer or nil) end
end

function _G.CodeHelpMarks(marks)
  if help_marks then help_marks('textDocument/publishDiagnostics', marks) end
end

local shared_questions = {
  ['textDocument/hover'] = true,
  ['textDocument/definition'] = true,
  ['textDocument/typeDefinition'] = true,
  ['textDocument/implementation'] = true,
  ['textDocument/references'] = true,
  ['textDocument/documentHighlight'] = true,
  ['textDocument/documentSymbol'] = true,
}

local function stand_in(dispatchers)
  local closed = false
  help_marks = dispatchers.notification
  return {
    request = function(method, params, done, arrived)
      help_last = help_last + 1
      local id = help_last
      -- Neovim keeps each question on a list of those still open until it is
      -- told the answer has arrived; untold, that list would only ever grow.
      local function answered(failure, answer)
        if arrived then arrived(id) end
        done(failure, answer)
      end
      if method == 'initialize' then
        vim.schedule(function()
          answered(nil, {
            capabilities = {
              textDocumentSync = { openClose = true, change = 0 }, -- told of a file opened, not of typing
              hoverProvider = true,
              definitionProvider = true,
              typeDefinitionProvider = true,
              implementationProvider = true,
              referencesProvider = true,
              documentHighlightProvider = true,
              documentSymbolProvider = true,
            },
          })
        end)
      elseif
        shared_questions[method]
        and tell_parent('CodeHelpAsk', { vim.v.servername, id, vim.uri_to_fname(params.textDocument.uri), method, params })
      then
        help_waiting[id] = answered
      else
        vim.schedule(function() answered(nil, nil) end)
      end
      return true, id
    end,
    notify = function(method, params)
      -- A file was opened here: the helper starts reading the project now,
      -- so it is ready by the time something is asked.
      if method == 'textDocument/didOpen' then
        tell_parent('CodeHelpWake', { vim.uri_to_fname(params.textDocument.uri), vim.v.servername })
      end
      return true
    end,
    is_closing = function() return closed end,
    terminate = function() closed = true end,
  }
end

if is_file_pane then
  vim.lsp.config('shared_help', {
    cmd = stand_in,
    filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
  })
  vim.lsp.enable('shared_help')
elseif helper_installed then
  -- Skipped on a machine without the server (npm i -g typescript-language-server
  -- typescript) rather than erroring on every file opened.
  vim.lsp.config('ts_ls', {
    handlers = {
      -- Errors found in a file a pane is showing are marked there too.
      ['textDocument/publishDiagnostics'] = function(failure, marks, context)
        vim.lsp.diagnostic.on_publish_diagnostics(failure, marks, context)
        for address in pairs(marks and help_readers[vim.uri_to_fname(marks.uri)] or {}) do
          tell_pane(address, 'CodeHelpMarks', { marks })
        end
      end,
    },
  })
  vim.lsp.enable('ts_ls')
end

-- ── Following an agent into a worktree ─────────────────────────────────────
--
-- An agent that starts a piece of work moves into a git worktree, a second
-- copy of the project in another folder. This Neovim moves there with it: the
-- folder view follows the working folder by itself, and so does everything Rex
-- opens from this pane, since Rex starts a search or lazygit in the folder of
-- the program running in the pane.
--
-- It moves between projects only, to the top of the one the agent is now in.
-- An agent also steps into subfolders of the same project all the time
-- (cd packages/web); following those would narrow the folder view under the
-- reader and make the helper read the whole project again on every step.
local function project_of(folder)
  -- A `$` in a folder's name is part of the name, not a variable to fill in.
  return vim.fs.normalize(vim.fs.root(folder, '.git') or folder, { expand_env = false })
end

local function work_in(folder)
  if vim.fn.isdirectory(folder) == 0 then return end
  folder = project_of(folder)
  local here = vim.uv.cwd() -- nil in a folder that has been removed
  if here and folder == project_of(here) then return end
  vim.cmd.cd(vim.fn.fnameescape(folder))
  -- The helper has read the project that was left, which is of no use here.
  -- It goes, with the unseen copies of files it was reading for the panes; a
  -- new one starts when a pane next opens a file.
  for file in pairs(help_readers) do
    local buf = vim.fn.bufnr(file)
    -- Only a copy no window shows, in this tab or any other.
    if buf ~= -1 and #vim.fn.win_findbuf(buf) == 0 and not vim.bo[buf].modified then
      pcall(vim.api.nvim_buf_delete, buf, { force = true })
    end
  end
  help_readers = {}
  for _, helper in ipairs(vim.lsp.get_clients({ name = 'ts_ls' })) do
    if next(helper.attached_buffers) == nil then helper:stop() end
  end
  vim.notify('Now in ' .. vim.fn.fnamemodify(folder, ':~'))
end

-- An agent that is done removes its worktree, and Neovim may still be in it.
-- A program in a removed folder is nowhere: the folder view, the searches and
-- anything started from this pane fail. Neovim then moves to the project of
-- the nearest folder that is still there, which for a worktree kept inside its
-- project is the project it was a copy of.
local last_folder = vim.uv.cwd() or vim.env.PWD or ''
vim.api.nvim_create_autocmd('DirChanged', {
  callback = function() last_folder = vim.uv.cwd() or last_folder end,
})

leave_removed_folder = function()
  if vim.uv.cwd() then return end
  local still_there = last_folder
  -- A shell started in a removed folder cannot say where it was (PWD is ".").
  if still_there:sub(1, 1) ~= '/' then still_there = assert(vim.uv.os_homedir()) end
  while vim.fn.isdirectory(still_there) == 0 do
    still_there = vim.fs.dirname(still_there)
  end
  vim.notify('The working folder has been removed')
  work_in(still_there)
end
leave_removed_folder() -- Neovim may have been started in one

-- Called from outside by claude/follow-agent.sh, a Claude Code hook, in every
-- Neovim that is listening: `event` is what the hook was told, as JSON, and
-- `agent_pane` the Rex pane the agent runs in. Only a Neovim in that same tab
-- follows; one in another tab belongs to other work.
function _G.AgentMoved(event, agent_pane)
  if not rex_panes then return end
  local read, moved = pcall(vim.json.decode, event)
  local folder = read and type(moved) == 'table' and (moved.new_cwd or moved.cwd)
  if type(folder) ~= 'string' or type(agent_pane) ~= 'string' then return end
  rex_call({ 'api', 'call', '-s', vim.env.REX_BLOCK, 'session.view' }, function(view)
    for _, tab in ipairs(view and view.windows or {}) do
      -- Pane names are unique, so finding both anywhere in the tab's
      -- description is enough; how Rex nests its layout does not matter.
      local described = vim.json.encode(tab)
      if described:find(vim.env.REX_BLOCK, 1, true) and described:find(agent_pane, 1, true) then
        return work_in(folder)
      end
    end
  end)
end

vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    if client:supports_method('textDocument/completion') then
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
    vim.keymap.set('n', 'gd', vim.lsp.buf.definition, { buffer = ev.buf, desc = 'Go to definition' })
  end,
})
vim.o.completeopt = 'menuone,noselect,popup'

-- ── Shortcut hints ─────────────────────────────────────────────────────────

local wk = require('which-key')
wk.setup({ preset = 'helix' })
wk.add({
  { '<leader>a', group = 'Claude' },
  { '<leader>g', group = 'Git' },
  { '<leader>h', group = 'This change' },
})
