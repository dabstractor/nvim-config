--[[ -- [[ Basic Keymaps ]]
--  See `:help vim.keymap.set()`
local map = require 'utils.map'

require 'concessions'

local tab_leader = vim.g.tab_leader
local window_leader = vim.g.window_leader

local panes = require 'utils.panes' -- pane ops: close ladder actions, resize helpers
local scroll = require 'utils.scroll' -- encoder/wheel layers; owns the resize tail timer

-- Esc cancels a live resize sequence; otherwise keep its normal behavior.
vim.opt.hlsearch = true

map('n', '<Esc>', function()
  if scroll.active() then
    scroll.cancel()
  else
    vim.cmd.nohlsearch()
  end
end, { desc = 'Cancel pane resize or clear search highlight' })
-- Exit terminal mode in the builtin terminal with a shortcut that is a bit easier
-- for people to discover. Otherwise, you normally need to press <C-\><C-n>, which
-- is not what someone will guess without a bit more experience.

-- Diagnostic keymaps
map('n', '[d', vim.diagnostic.goto_prev, { desc = 'Go to previous [D]iagnostic message' })
map('n', ']d', vim.diagnostic.goto_next, { desc = 'Go to next [D]iagnostic message' })
-- Diagnostic float moved off <leader>e (which collided with the old escape.nvim binding).
-- `gl` is the conventional LazyVim binding for line diagnostics.
map('n', 'gl', vim.diagnostic.open_float, { desc = 'Show diagnostic float' })

-- Double-space jump navigation for prose cleanup:
--   ]<Space> / [<Space>  next / prev run of 2+ spaces (the bracket
--                        Prev/Next family — sibling of builtin ]s spell,
--                        ]d define, ]q quickfix)
--   ; / ,                repeat the jump (falls back to native f/t repeat
--                        after any other movement)
-- Lands on the first space of the run so `x` fixes it. Details and tests:
-- lua/utils/double_space.lua
require('utils.double_space').setup(map)

map('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })

--
-- NOTE: This won't work in all terminal emulators/tmux/etc. Try your own mapping
-- or just use <C-\><C-n> to exit terminal mode

map('t', '<C-c>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

map({ 'n', 'v', 'i' }, '<C-c>', '"+', { desc = 'Activate system clipboard', silent = true, noremap = true })

-- Buffer Navigation
-- <Leader>1-9 will jump to that tab
for i = 1, 9 do
  map('n', '<Leader>' .. i, function()
    require('utils.buffers').switch_to_tab(i)
  end, { desc = 'Go to buffer ' .. i })
end

-- Keybinds to make split navigation easier.
--  Use CTRL+<hjkl> to switch between windows
--  See `:help wincmd` for a list of all window commands
map('n', '<C-h>', ':winc h<cr>', { desc = 'Move focus to the left pane', silent = true })
map('n', '<C-l>', ':winc l<cr>', { desc = 'Move focus to the right pane', silent = true })
map('n', '<C-k>', ':winc k<cr>', { desc = 'Move focus to the upper pane', silent = true })
map('n', '<C-j>', ':winc j<cr>', { desc = 'Move focus to the lower pane', silent = true })

-- Window tiling
map({ 'n', 'i' }, '<C-A-o>', ':only<cr>', { desc = 'Pane becomes the only one', silent = true })
-- map({ 'n', 'i' }, '<C-A-w>', ':close<cr>', { desc = 'Pane Close', silent = true })

-- Auto-pane (size-aware smart split) is provided by the nvim-auto-pane plugin
-- (~/projects/nvim-auto-pane), a Lua port of tmux-auto-pane. Its <C-w><CR> /
-- <C-w><C-CR> bindings and the min-columns / min-rows / aspect-ratio /
-- right-width options are configured in lua/plugins/auto-pane.lua. The helpers
-- that used to live here (widen_right_pane_if_pair, get_auto_split_direction,
-- auto_pane, auto_pane_new) moved into that plugin.

-- Open a side-by-side pane (vsplit/vnew) at the default (equal) width — these
-- manual opens are independent of auto-pane's right-width sizing. Restores
-- insert mode afterward, matching the old `<Esc>…i` string mappings these keys
-- used before becoming function callbacks.
local function open_right(split_cmd)
  local was_insert = vim.fn.mode() == 'i'
  vim.cmd(split_cmd)
  if was_insert then
    vim.cmd 'startinsert'
  end
end

map({ 'n', 'i' }, '<C-A-h>', function()
  open_right 'vnew'
end, { desc = 'Pane open to the right', silent = true })
map({ 'n', 'i' }, '<C-A-l>', function()
  open_right 'vsplit'
end, { desc = 'Pane open to the right (current file)', silent = true })
map({ 'n', 'i' }, '<C-A-j>', ':new<cr>', { desc = 'Pane open below', silent = true })
map({ 'n', 'i' }, '<C-A-k>', ':split<cr>', { desc = 'Pane open below', silent = true })

-- Window tile resizing (the guarded/smart resize helpers live in utils.panes)
map({ 'n', 'i' }, '<C-S-A-h>', ':vertical resize -2<cr>', { desc = 'Resize vertical pane down', silent = true })
map({ 'n', 'i' }, '<C-S-A-j>', function()
  panes.resize_vertical(-2)
end, { desc = 'Resize horizontal pane down', silent = true })
map({ 'n', 'i' }, '<C-S-A-k>', ':resize +2<cr>', { desc = 'Resize horizontal pane up', silent = true })
map({ 'n', 'i' }, '<C-S-A-l>', ':vertical resize +2<cr>', { desc = 'Resize vertical pane up', silent = true })

-- <C-A-(S-)wheel> resize with a fixed step of 2; the configurable step is in utils.scroll
map({ 'n', 'i' }, '<C-A-ScrollWheelUp>', function()
  panes.smart_resize_horizontal(-1, 2)
end, { desc = 'Resize vertical pane left', silent = true })
map({ 'n', 'i' }, '<C-A-ScrollWheelDown>', function()
  panes.smart_resize_horizontal(1, 2)
end, { desc = 'Resize vertical pane right', silent = true })
map({ 'n', 'i' }, '<C-A-S-ScrollWheelDown>', function()
  panes.smart_resize_vertical(1, 2)
end, { desc = 'Resize horizontal pane up', silent = true })
map({ 'n', 'i' }, '<C-A-S-ScrollWheelUp>', function()
  panes.smart_resize_vertical(-1, 2)
end, { desc = 'Resize horizontal pane down', silent = true })

-- Custom mappings

map('n', '<C-CR>', ':', { desc = 'CMD enter command mode' })

-- Generic Text Editor mappings --

-- map Ctrl + s to Save
map({ 'n', 'i' }, '<C-s>', ':w<CR>', { desc = 'Save File', silent = true, noremap = true })
-- map('n', '<Leader>s', ':w<CR>', { desc = 'Save File', silent = true })

-- map Ctrl+F to telescope live_grep_args (live grep with args)
map({ 'n', 'i' }, '<C-S-f>', '<cmd>Telescope live_grep_args<cr>', { desc = 'Find Text in Files (Normal Mode)' })

-- ── Close ladder: one key, escalating by modifier, under the window leader ──
-- Same key row-for-row in tmux (prefix C-Space) and Hyprland (window-leader
-- mode); the cross-environment table is docs/keymap-standard.md.
-- Design rule for a Ctrl-based leader: holding Ctrl a beat too long turns `c`
-- into `<C-c>`, so that slot must be non-destructive. `C` (Shift) is safe as
-- the destructive step: Ctrl+Shift+c is its own key under extended keys and
-- collapses to `<C-c>`, never to `C`, without them.
-- All modes (n/i/v/o/t/c; i covers Replace, v covers Select). Insert/Visual
-- <C-w> (delete word) is deliberately sacrificed; both wait out 'timeoutlen'.
-- Set via vim.keymap.set directly: utils/map appends " (x mode)" to desc
-- cumulatively per mode, which would produce 6 growing descriptions.
local CLOSE_MODES = { 'n', 'i', 'v', 'o', 't', 'c' }
local close_ladder = {
  { 'c', panes.close, 'Close pane (keep buffer)' },
  { 'C', panes.wipe, 'Close pane and wipe its buffer' },
  { '<C-c>', panes.only, 'Close other panes (keep buffers)' },
  { '<A-c>', panes.close_tab, 'Close tab (keep buffers)' },
  { '<C-S-c>', panes.wipe_others, 'Close other panes and wipe their buffers' },
  -- free slots: '<C-A-c>', '<A-C>' (Alt+Shift+c), '<C-S-A-c>'
}
for _, row in ipairs(close_ladder) do
  local key, action, desc = row[1], row[2], row[3]
  vim.keymap.set(CLOSE_MODES, window_leader .. key, function()
    panes.to_normal_mode()
    action()
  end, { desc = desc, silent = true })
end

-- map({ 'i', 'n' }, '<C-w>', closeTab, { desc = 'Close File', silent = true })
-- map({ 'i', 'n' }, '<C-S-w>', ':bd!<cr>', { desc = 'Close File (forced)', silent = true })
-- map({ 'i', 'n', 'v' }, '<C-A-q>', closeTab, { desc = 'Pane Close', silent = true })
-- map({ 'i', 'n', 'v' }, '<C-q>', ':bd<cr>', { desc = 'Close File', silent = true })
-- map({ 'i', 'n', 'v' }, '<C-q><C-q>', ':bd!<cr>', { desc = 'Close File', silent = true })
-- map({ 'i', 'n', 'v' }, '<C-q><C-q><C-q>', ':q<cr>', { desc = 'Close File', silent = true })
-- map({ 'i', 'n', 'v' }, '<C-q><C-q><C-q><C-q>', ':q!<cr>', { desc = 'Close File', silent = true })
-- map({ 'i', 'n', 'v' }, '<C-q><C-q><C-q><C-q>', ':q!<cr>', { desc = 'Close File', silent = true })

-- New buffer. Was <C-t>, but <C-t> is now the tab-command leader (see "Tabs"
-- block below). Moved under the window leader as <C-w>t. This intentionally
-- overrides the default <C-w>t ("cursor to top-left window"), which was unused.
map('n', window_leader .. 't', '<cmd>enew<cr>', { desc = 'New Buffer', silent = true, noremap = true })

-- <C-w>h/j/k/l (n and t): move inside nvim; at a border, hand off to tmux, which
-- moves to the adjacent pane or (tmux-native) wraps to the opposite side when
-- the pane is at the screen edge. Outside tmux: native <C-w> chords.
-- In tmux the C-Space leader sends C-w to nvim panes, so the same thumb-key
-- motion (C-Space+h/j/k/l) works here and in shell panes (prefix+h/j/k/l).
-- Deliberately ONLY the <C-w> chords: <C-h/j/k/l> above are left untouched.
-- A second key slower than 'timeoutlen' falls back to the native <C-w> cmd.
do
  local tmux_nav = require 'utils.tmux_nav'
  local descs = { h = 'left', j = 'down', k = 'up', l = 'right' }
  for dir, word in pairs(descs) do
    vim.keymap.set({ 'n', 't' }, '<C-w>' .. dir, function()
      tmux_nav.navigate(dir)
    end, { silent = true, desc = 'Window ' .. word .. ' or tmux pane' })
  end
  -- Leader double/triple taps are detected by tmux (tmux.conf root binding) and
  -- need two things from nvim, inside tmux only:
  --  * <C-w><Esc>: the "slow double" terminator -- closes nvim's pending leader
  --    chord as a silent no-op before tmux takes over (natively CTRL-W+Esc is
  --    just a bell, and 'belloff'=all). Free chord, not used by anything else.
  --  * the chord-done notice in utils.tmux_nav.lua (clears tmux's @leader_seen).
  -- Your <C-w><C-w> (telescope buffers) is untouched: a quick double tap (<=0.15s) sends
  -- both C-w to nvim; a quick triple tap closes the picker (Esc) and bails to
  -- tmux; a slow double tap (>=0.15s) bails to tmux. leader h / leader l are
  -- plain, instant nvim chords as before.
  if tmux_nav.in_tmux() then
    vim.keymap.set({ 'n', 'i', 'v', 'o', 't', 'c' }, '<C-w><Esc>', '<Nop>', { silent = true })
  end
end

-- Save all and quit (Neovim only; contract in docs/quit-keybindings-handoff.md).
-- `<leader>wq` writes every modified *named* normal file buffer (hidden,
-- unlisted, other tabs, and not-yet-existing new files alike) with a plain
-- `:update` inside `nvim_buf_call()`, re-checking eligibility right before each
-- write because earlier write hooks may save, delete, or repurpose later
-- buffers. Any failed write, or any buffer still (or newly) dirty after the
-- pass, keeps Neovim open and is reported; nothing is retried. Unnamed drafts,
-- special/plugin buffers, and terminals are never written — the final `:qa!`
-- discards them (the `!` is for quitting, never for writing).
-- `<leader>qq` is a plain `:qa!`: quit now, no save pass, no prompt.
-- Both are also bound under the window leader, <C-w>: `<C-w>wq` / `<C-w>qq`.
-- Builtin `CTRL-W w` (next window) is unaffected, only waiting out the normal
-- timeout when no `q` follows — same prefix arrangement as `<leader>q`/`qq`.
-- `<leader>q` (diagnostics location list) keeps no `nowait`: it still fires on
-- its own after the normal timeout, while `qq` wins inside it.
local function modified_file_path(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return nil
  end
  if not vim.bo[buf].modified or vim.bo[buf].buftype ~= '' then
    return nil
  end
  local path = vim.api.nvim_buf_get_name(buf)
  return path ~= '' and path or nil
end

local function save_all_and_quit()
  local problems = {}
  local failed = {}

  for _, info in ipairs(vim.fn.getbufinfo { bufmodified = 1 }) do
    local buf = info.bufnr
    local path = modified_file_path(buf)
    if path then
      local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
        vim.cmd.update()
      end)
      if not ok then
        failed[buf] = true
        problems[#problems + 1] = path .. ': ' .. tostring(err)
      end
    end
  end

  for _, info in ipairs(vim.fn.getbufinfo { bufmodified = 1 }) do
    local path = modified_file_path(info.bufnr)
    if path and not failed[info.bufnr] then
      problems[#problems + 1] = path .. ': still modified after the save pass'
    end
  end

  if #problems > 0 then
    vim.notify('Not quitting:\n' .. table.concat(problems, '\n'), vim.log.levels.ERROR)
    return
  end

  vim.cmd 'qa!'
end

map('n', '<leader>ww', ':w!<CR>', { desc = 'Save current file' })
map('n', '<leader>wq', save_all_and_quit, { desc = 'Save all named files and quit' })
map('n', '<leader>qq', '<cmd>qa!<CR>', { desc = 'Quit all without saving' })
map('n', window_leader .. 'wq', save_all_and_quit, { desc = 'Save all named files and quit' })
map('n', window_leader .. 'qq', '<cmd>qa!<CR>', { desc = 'Quit all without saving' })

-- map Ctrl + ] and Ctrl + [ to indent/unindent code
map({ 'n', 'i' }, '<C-]>', '>>', { desc = 'Indent', silent = true })
map({ 'n', 'i' }, '<C-[>', '<<', { desc = 'Indent Backward', silent = true })
map('v', '<C-[>', '<gv', { desc = 'Indent Backward (Visual Mode)', silent = true })
map('v', '<C-]>', '>gv', { desc = 'Indent (Visual Mode)', silent = true })
map({ 'n', 'i' }, '<C-ScrollWheelRight>', '>>', { desc = 'Indent', silent = true })
map({ 'n', 'i' }, '<C-ScrollWheelLeft>', '<<', { desc = 'Indent Backward', silent = true })
map('v', '<C-ScrollWheelRight>', '>gv', { desc = 'Indent (Visual Mode)', silent = true })
map('v', '<C-ScrollWheelLeft>', '<gv', { desc = 'Indent Backward (Visual Mode)', silent = true })

-- map Ctrl+Shift+t to reopen last closed tab with LastBuf
map({ 'n', 'i' }, '<C-S-t>', ':LastBuf', { desc = 'Reopen last closed tab', silent = true })

-- map Ctrl + b to Neotree open
map({ 'n', 'i' }, '<C-b>', '<cmd>NvimTreeToggle<cr>', { desc = 'Toggle Neotree (Normal Mode)' })

-- map Ctrl+P to telescope find Files
map({ 'n', 'i', 'v' }, '<C-P>', '<cmd>Telescope find_files<cr>', { desc = 'Find Files (Normal Mode)', noremap = true })
-- map("i", "<C-p>", "<cmd>Telescope find_files<cr>", { desc = "Find Files (Normal Mode)" })

-- Ctrl+Shift+P to toggle command menu (":")
map({ 'n', 'i' }, '<C-S-p>', ':Telescope buffers<cr>', { desc = 'Fuzzy Find In Open Buffers', silent = true })

-- map Ctrl+A to select all
map({ 'n', 'i' }, '<C-a>', '<cmd>normal ggVG<cr>', { desc = 'Select all (Normal Mode)', silent = true })

-- Commenting: Neovim's native `gc`/`gcc`/`gb` (built into 0.10+), context-aware via
-- ts-comments.nvim (e.g. JSX gets {/* */}). <C-/> is an alias for muscle memory.
--
-- Most terminals transmit Ctrl+/ as <C-_> (Ctrl+underscore) rather than <C-/>, so we
-- bind BOTH forms: <C-/> fires in Neovide / supporting terminals, <C-_> covers the rest.
map('n', '<C-/>', 'gcc', { remap = true, desc = 'Comment line', silent = true })
map('n', '<C-_>', 'gcc', { remap = true, desc = 'Comment line', silent = true })
map('i', '<C-/>', '<C-o>gcc', { remap = true, desc = 'Comment line', silent = true })
map('i', '<C-_>', '<C-o>gcc', { remap = true, desc = 'Comment line', silent = true })
map('v', '<C-/>', 'gc', { remap = true, desc = 'Comment selection (line)', silent = true })
map('v', '<C-_>', 'gc', { remap = true, desc = 'Comment selection (line)', silent = true })
map('v', '<C-A-/>', 'gb', { remap = true, desc = 'Comment selection (block)', silent = true })
map('v', '<C-Alt-/>', 'gb', { remap = true, desc = 'Comment selection (block)', silent = true })
map('v', '<C-S>?', 'gb', { remap = true, desc = 'Comment selection (block)', silent = true })

-- map Ctrl + o to open project
map('n', '<Leader>oo', ':cd ~/', { noremap = true, desc = 'Open Project' })

-- map Ctrl + Shift + o to open file
map('n', '<Leader>of', ':e ', { noremap = true, desc = 'Open File' })

-- map ~ to open project
map('n', '~', ':cd ~/', { noremap = true, desc = 'Open Home Directory' })

-- map ! to run shell command
map('n', '!', ':! ', { noremap = true, desc = 'Run shell command' })

-- !! to run shell command and output back to terminal
map('n', '!!', ':r! ', { noremap = true, desc = 'Run shell command' })
map('n', '!c', ':r! cat ', { noremap = true, desc = 'Run shell command' })
map('n', '!e', ':r! echo ', { noremap = true, desc = 'Run shell command' })
-- capture input
map('v', '!!', '"zy:r! <C-r>z', { noremap = true, desc = 'Run shell command' })

-- map Ctrl+! to run shell command with output to buffer
map('n', '<C-1>', ':r! ', { noremap = true, desc = 'Run shell command output to buffer' })

-- map Space + lg to LazyGit
map('n', '<Leader>lg', '<cmd>LazyGit<cr>', { desc = 'LazyGit', silent = true })
--
-- map Space + ld to LazyDocker
map('n', '<Leader>ld', '<cmd>LazyDocker<cr>', { desc = 'LazyDocker', silent = true })

-- map Space + gd to Gitsigns diffthis
map('n', '<Leader>gd', '<cmd>Gitsigns diffthis<cr>', { desc = 'Git Diff (Normal Mode)' })
map('n', '<Leader>gg', '<cmd>Neogit<cr>', { desc = 'Neogit' })

-- map <Tab> to next buffer
map('n', '<Tab>', '<cmd>bnext<cr>', { desc = 'Switch to next tab' })
map('n', '<S-Tab>', '<cmd>bprevious<cr>', { desc = 'Switch to next tab' })

-- map Ctrl+Shift+Enter to ZenMode
map({ 'n', 'i', 'v' }, '<C-S-Enter>', '<cmd>ZenMode<cr>', { desc = 'Zen Mode' })

-- Undo/Redo
map({ 'n', 'i', 'v' }, '<C-z>', 'u', { desc = 'Undo' })
map({ 'n', 'i', 'v' }, '<C-y>', '<C-r>', { desc = 'Redo' })
map({ 'n', 'i', 'v' }, '<C-S-z>', '<C-r>', { desc = 'Redo' })

-- Tabs
map({ 'n', 'i', 'v' }, '<C-S-t>', '<C-o>', { desc = 'Open last closed buffer' })

-- Minimap
map({ 'n', 'v' }, '<Leader>m', ":lua require('mini.map').toggle()<cr>", { desc = 'Toggle Minimap', silent = true })

-- Move lines up and down
map({ 'n', 'i' }, '<C-S-j>', ':m +1<cr>', { desc = 'Move line down', silent = true })
map({ 'n', 'i' }, '<C-S-k>', ':m -2<cr>', { desc = 'Move line up', silent = true })
map('v', '<C-S-j>', ":m '>+1<cr>gv=gv", { desc = 'Move line down', silent = true })
map('v', '<C-S-k>', ":m '<-2<cr>gv=gv", { desc = 'Move line up', silent = true })

-- Map <leader>rw to replace all instances of current word
map('n', '<leader>rw', ':%s/\\<<C-r><C-w>\\>//g<left><left>', { noremap = true, desc = 'Replace all instances of current word' })

-- Undo Tree
map({ 'i', 'n' }, '<C-S-u>', '<cmd>UndotreeToggle<cr>', { desc = 'Toggle Undo Tree' })
map({ 'n', 'i', 'v' }, '<C-A-S-U>', '<cmd>UndotreeToggle<cr>', { desc = 'Toggle Undo Tree', silent = true })

-- BufSurf
map({ 'n', 'i', 'v' }, '<A-l>', '<cmd>BufSurfForward<cr>', { desc = 'BufSurf forward', noremap = true, silent = true })
map({ 'n', 'i', 'v' }, '<A-h>', '<cmd>BufSurfBack<cr>', { desc = 'BufSurf back', noremap = true, silent = true })
map({ 'n', 'i', 'v' }, '<A-ScrollWheelDown>', '<cmd>BufSurfForward<cr>', { desc = 'BufSurf forward', noremap = true, silent = true })
map({ 'n', 'i', 'v' }, '<A-ScrollWheelUp>', '<cmd>BufSurfBack<cr>', { desc = 'BufSurf back', noremap = true, silent = true })
map({ 'n', 'i', 'v' }, '<X1Mouse>', '<cmd>BufSurfBack<cr>', { desc = 'Navigate back', noremap = true, silent = true })
map({ 'n', 'i', 'v' }, '<X2Mouse>', '<cmd>BufSurfForward<cr>', { desc = 'Navigate forward', noremap = true, silent = true })

-- Tabs

map({ 'n', 'v' }, '<leader>n', ':enew<cr>', { desc = 'Blank new file', silent = true, noremap = true })
-- Tab commands. Prefix is <C-t> (was <leader>t). <C-t> used to be "new buffer"
-- above; that action moved to <C-w>t.
map({ 'n', 'v' }, tab_leader .. 't', ':tab split<cr>', { desc = 'New Tab', silent = true, noremap = true })
map({ 'n', 'v' }, tab_leader .. 'c', ':tabclose<cr>', { desc = 'Close tab', silent = true, noremap = true })
map({ 'n', 'v' }, tab_leader .. 'l', ':tabnext<cr>', { desc = 'Next tab', silent = true, noremap = true })
map({ 'n', 'v' }, tab_leader .. 'h', ':tabprevious<cr>', { desc = 'Previous tab', silent = true, noremap = true })
map({ 'n', 'v' }, '<leader>l', '<cmd>tabnext<cr>', { desc = 'Switch to next tab' })
map({ 'n', 'v' }, '<leader>h', '<cmd>tabprevious<cr>', { desc = 'Switch to previous tab' })

-- String escape/unescape toggle (replaces the old escape.nvim that errored).
-- <leader>es toggles the current line / selection between {"a":"b"} and {\"a\":\"b\"}.
map('n', '<leader>es', function()
  require('utils.escape').line()
end, { desc = '[E]scape [s]tring toggle' })
map('x', '<leader>es', function()
  require('utils.escape').selection()
end, { desc = '[E]scape [s]tring toggle (selection)' })

-- DapInfo
map('n', '<leader>br', '<cmd>DapInfoRevealBp<cr>', { desc = 'Dap Info Show Breakpoint Info', silent = true })
map('n', '<leader>bn', '<cmd>DapInfoNextBp<cr>', { desc = 'Dap Info Next Breakpoint', silent = true })
map('n', '<leader>bp', '<cmd>DapInfoPrevBp<cr>', { desc = 'Dap Info Previous Breakpoint', silent = true })
map('n', '<leader>bu', '<cmd>DapInfoUpdateBp<cr>', { desc = 'Dap Info Update Breakpoint', silent = true })

-- CodeCompanion
map('n', '<leader>cc', '<cmd>CodeCompanionChat<cr>', { desc = 'Code Companion Prompt Chat', silent = true })
map('n', '<leader>cm', '<cmd>CodeCompanionCmd<cr>', { desc = 'Code Companion Prompt Command', silent = true })
map('n', '<leader>cp', '<cmd>CodeCompanion<cr>', { desc = 'Code Companion Prompt', silent = true })
map('n', '<leader>cn', '<cmd>CodeCompanionActions<cr>', { desc = 'Code Companion Actions', silent = true })

map('v', '<leader>cc', "<cmd>'<,'>CodeCompanionChat<cr>", { desc = 'Code Companion Prompt Chat', silent = true })
map('v', '<leader>cm', "<cmd>'<,'>CodeCompanionCmd<cr>", { desc = 'Code Companion Prompt Command', silent = true })
map('v', '<leader>cp', "<cmd>'<,'>CodeCompanion<cr>", { desc = 'Code Companion Prompt', silent = true })
map('v', '<leader>cn', "<cmd>'<,'>CodeCompanionActions<cr>", { desc = 'Code Companion Actions', silent = true })

map('n', 'gV', '`[v`]', { desc = 'Resume last selection' })

map('n', '<C-S-y>', 'y^', { desc = 'Yank to beginning of line' })
map('n', 'Y', 'y$', { desc = 'Yank to end of line' })

-- Encoder / wheel scroll and resize layers (bare, S-, C-, C-S-; leader + tick
-- and tail-repeat resize). Spec and bindings live in utils/scroll.lua.
scroll.setup(window_leader)

-- diffview
map({ 'n', 'i', 'v' }, '<leader>dv', '<cmd>DiffviewOpen<cr>', { desc = 'DiffViewToggle', noremap = true, silent = true })

map({ 'n', 'i', 'v' }, '<Mouse4>', '<cmd>BufSurfBack<cr>', { desc = 'Navigate back', silent = true })
map({ 'n', 'i', 'v' }, '<Mouse5>', '<cmd>BufSurfForward<cr>', { desc = 'Navigate forward', silent = true })

-- Add normal paste back into command mode:
map('c', '<C-S-V>', '<C-R>*', { desc = 'Paste from clipboard' })

-- map({ 'n', 'v' }, '<leader>fi', '*"/si([ \'?.1)/ 1\1}}')
-- (The global <leader>ds "clear trailing whitespace" binding was removed: it had
-- no desc and collided with the LSP <leader>ds "Document Symbols" mapping. The
-- LSP binding is kept, so <leader>ds = Document Symbols in LSP buffers.)

-- Personal keymaps (formerly in lua/user/keymaps.lua) can be added here using `map`.
