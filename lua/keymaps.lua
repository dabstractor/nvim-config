--[[ -- [[ Basic Keymaps ]]
--  See `:help vim.keymap.set()`
local map = require 'utils.map'

require 'concessions'

local tab_leader = vim.g.tab_leader
local window_leader = vim.g.window_leader

-- Store a monotonic deadline, not temporary mappings that need a timer to
-- restore them. Even input processed before scheduled callbacks sees expiry.
local RESIZE_REPEAT_NS = 800 * 1000 * 1000
local resize_until = 0

local function resize_active()
  return vim.uv.hrtime() < resize_until
end

-- Esc cancels a live resize sequence; otherwise keep its normal behavior.
vim.opt.hlsearch = true

map('n', '<Esc>', function()
  if resize_active() then
    resize_until = 0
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

-- A window with no vertical neighbors (nothing directly above or below it)
-- has nowhere to donate height: `:resize -2` would shrink it and strand dead
-- rows above the command-line area. Guard height shrinks against that; height
-- growth and all width resizes stay unguarded.
local function has_vertical_neighbor()
  local current_win = vim.fn.winnr()
  return vim.fn.winnr 'j' ~= current_win or vim.fn.winnr 'k' ~= current_win
end

-- Resize the current window's height by `amount` rows (negative = shrink),
-- refusing to shrink when no vertical neighbor can absorb the freed rows.
local function resize_vertical(amount)
  if amount < 0 and not has_vertical_neighbor() then
    return
  end
  vim.cmd('resize ' .. (amount > 0 and '+' or '') .. amount)
end

-- Window tile resizing
map({ 'n', 'i' }, '<C-S-A-h>', ':vertical resize -2<cr>', { desc = 'Resize vertical pane down', silent = true })
map({ 'n', 'i' }, '<C-S-A-j>', function()
  resize_vertical(-2)
end, { desc = 'Resize horizontal pane down', silent = true })
map({ 'n', 'i' }, '<C-S-A-k>', ':resize +2<cr>', { desc = 'Resize horizontal pane up', silent = true })
map({ 'n', 'i' }, '<C-S-A-l>', ':vertical resize +2<cr>', { desc = 'Resize vertical pane up', silent = true })

-- Smart resize functions that detect edge windows and reverse behavior
local function smart_resize_horizontal(direction)
  return function()
    local current_win = vim.fn.winnr()
    local rightmost_win = vim.fn.winnr 'l'
    local is_rightmost = current_win == rightmost_win

    if is_rightmost then
      -- Reverse direction for rightmost window
      vim.cmd('vertical resize ' .. (direction > 0 and '-2' or '+2'))
    else
      vim.cmd('vertical resize ' .. (direction > 0 and '+2' or '-2'))
    end
  end
end

local function smart_resize_vertical(direction)
  return function()
    local current_win = vim.fn.winnr()
    local bottommost_win = vim.fn.winnr 'j'
    local is_bottommost = current_win == bottommost_win

    -- Reverse direction for bottommost window (same mapping as before), then
    -- run the guarded height resize — the guard only bites effective shrinks.
    local sign = (direction > 0) ~= is_bottommost and 1 or -1
    resize_vertical(sign * 2)
  end
end

map({ 'n', 'i' }, '<C-A-ScrollWheelUp>', smart_resize_horizontal(-1), { desc = 'Resize vertical pane left', silent = true })
map({ 'n', 'i' }, '<C-A-ScrollWheelDown>', smart_resize_horizontal(1), { desc = 'Resize vertical pane right', silent = true })
map({ 'n', 'i' }, '<C-A-S-ScrollWheelDown>', smart_resize_vertical(1), { desc = 'Resize horizontal pane up', silent = true })
map({ 'n', 'i' }, '<C-A-S-ScrollWheelUp>', smart_resize_vertical(-1), { desc = 'Resize horizontal pane down', silent = true })

-- Custom mappings

map('n', '<C-CR>', ':', { desc = 'CMD enter command mode' })

-- Generic Text Editor mappings --

-- map Ctrl + s to Save
map({ 'n', 'i' }, '<C-s>', ':w<CR>', { desc = 'Save File', silent = true, noremap = true })
-- map('n', '<Leader>s', ':w<CR>', { desc = 'Save File', silent = true })

-- map Ctrl+F to telescope live_grep_args (live grep with args)
map({ 'n', 'i' }, '<C-S-f>', '<cmd>Telescope live_grep_args<cr>', { desc = 'Find Text in Files (Normal Mode)' })

-- <C-w>c: close the current pane. Base of a tmux-style pane -> window ->
-- session close sequence (later steps to be built on this). Overrides builtin
-- CTRL-W c, a hard-coded :close (window.c do_window case 'c'). With other panes
-- in the tab, :close removes just this pane. As the last pane of a tab while
-- other tabs exist, :close takes the tab with it (builtin behavior). As the
-- last pane of the last tab, builtin :close fails with E444 "Cannot close last
-- window"; instead blank the pane with :enew so Neovim stays open. Floating
-- windows don't count as panes, matching :close's own last_window() check.
-- All modes (n/i/v/o/t/c; i covers Replace, v covers Select). Insert/Visual
-- <C-w> (delete word) is deliberately sacrificed; both now wait out 'timeoutlen'.
-- Insert/Replace/Terminal-input and Visual/Select are exited first so the
-- surviving pane lands in Normal mode: :close alone leaves Select mode active
-- in the survivor, and `:normal! <Esc>` inside a callback does not stick.
-- Set via vim.keymap.set directly: utils/map appends " (x mode)" to desc
-- cumulatively per mode, which would produce 6 growing descriptions.
local pane_count = function()
  local n = 0
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(win).relative == '' then
      n = n + 1
    end
  end
  return n
end

local close_pane = function()
  local m = vim.api.nvim_get_mode().mode
  if m:find '^[vVsS]' then
    vim.fn.feedkeys(vim.api.nvim_replace_termcodes('<Esc>', true, false, true), 'x')
  elseif m:find '^[iRrt]' then
    vim.cmd.stopinsert()
  end
  if pane_count() == 1 and #vim.api.nvim_list_tabpages() == 1 then
    vim.cmd.enew()
  else
    vim.cmd.close()
  end
end

vim.keymap.set({ 'n', 'i', 'v', 'o', 't', 'c' }, window_leader .. 'c', close_pane, { desc = 'Close pane', silent = true })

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

local makeScroll = function(direction)
  local axis = (direction == 'h' or direction == 'l') and 'h' or 'v'

  return function()
    -- print(vim.opt.scroll:get())
    -- print(vim.opt.sidescroll:get())

    local scroll = axis == 'v' and vim.opt.scroll:get() or vim.opt.sidescroll:get() or 1
    vim.api.nvim_feedkeys(scroll .. direction, 'n', true)
  end
end

local makeInsertScroll = function(direction)
  local scrollFn = makeScroll(direction)

  return function()
    vim.cmd 'stopinsert'
    scrollFn()
    vim.api.nvim_feedkeys('i', 'n', true)
  end
end

-- diffview
map({ 'n', 'i', 'v' }, '<leader>dv', '<cmd>DiffviewOpen<cr>', { desc = 'DiffViewToggle', noremap = true, silent = true })

-- <C-w> + wheel/arrow starts a resize sequence. Unprefixed wheel/arrow
-- events resize only within 1.5 seconds of the last resize input.
for _, binding in ipairs {
  { 'Left', 'h', smart_resize_horizontal(-1), 'narrower' },
  { 'Right', 'l', smart_resize_horizontal(1), 'wider' },
  { 'Up', 'k', smart_resize_vertical(-1), 'shorter' },
  { 'Down', 'j', smart_resize_vertical(1), 'taller' },
} do
  local direction, motion, resize, size = unpack(binding)
  local arrow = '<' .. direction .. '>'
  local wheel = '<ScrollWheel' .. direction .. '>'
  local plug = '<Plug>(PaneResize' .. direction .. ')'
  local resize_desc = 'Resize pane ' .. size
  local scroll_desc = 'Scroll ' .. direction:lower()
  local scroll = makeScroll(motion)
  local vertical = direction == 'Up' or direction == 'Down'

  local function check_resize_target()
    -- With no pane above or below, cancel repeat and use this very input
    -- as a normal scroll or arrow motion instead of swallowing it.
    if vertical and not has_vertical_neighbor() then
      resize_until = 0
      return false
    end
    return true
  end

  local function resize_and_repeat()
    resize()
    resize_until = vim.uv.hrtime() + RESIZE_REPEAT_NS
  end

  local function resize_or_scroll()
    if check_resize_target() then
      resize_and_repeat()
    else
      scroll()
    end
  end

  map('n', window_leader .. wheel, resize_or_scroll, { desc = resize_desc, silent = true })
  map('n', plug, resize_and_repeat, { desc = resize_desc, silent = true })
  -- Return the native arrow when not resizing, preserving counts and motions.
  -- The <Plug> runs after the expression, outside Neovim's textlock.
  map('n', window_leader .. arrow, function()
    return check_resize_target() and plug or arrow
  end, { desc = resize_desc, expr = true, silent = true })
  map('n', arrow, function()
    return resize_active() and check_resize_target() and plug or arrow
  end, { expr = true, silent = true })

  -- Ordinary wheel input still scrolls the focused pane, not the hovered one.
  map('n', wheel, function()
    if resize_active() then
      resize_or_scroll()
    else
      scroll()
    end
  end, { desc = scroll_desc })
  map('v', wheel, scroll, { desc = scroll_desc })
  map('i', wheel, makeInsertScroll(motion), { desc = scroll_desc, silent = true })
end

map({ 'n', 'i', 'v' }, '<S-ScrollWheelUp>', function()
  vim.api.nvim_feedkeys(math.floor(tonumber(vim.opt.lines:get()) / 2) .. 'k', 'mx', false)
end, { desc = 'Scroll up half a page', silent = true })
map({ 'n', 'i', 'v' }, '<S-ScrollWheelDown>', function()
  vim.api.nvim_feedkeys(math.floor(tonumber(vim.opt.lines:get()) / 2) .. 'j', 'mx', false)
end, { desc = 'Scroll down half a page', silent = true })
map({ 'n', 'i', 'v' }, '<C-ScrollWheelUp>', '{', { desc = 'Scroll up to whitespace', silent = true })
map({ 'n', 'i', 'v' }, '<C-ScrollWheelDown>', '}', { desc = 'Scroll down to whitespace', silent = true })
map({ 'n', 'i', 'v' }, '<Mouse4>', '<cmd>BufSurfBack<cr>', { desc = 'Navigate back', silent = true })
map({ 'n', 'i', 'v' }, '<Mouse5>', '<cmd>BufSurfForward<cr>', { desc = 'Navigate forward', silent = true })

-- Add normal paste back into command mode:
map('c', '<C-S-V>', '<C-R>*', { desc = 'Paste from clipboard' })

-- (The global <leader>ds "clear trailing whitespace" binding was removed: it had
-- no desc and collided with the LSP <leader>ds "Document Symbols" mapping. The
-- LSP binding is kept, so <leader>ds = Document Symbols in LSP buffers.)

-- Personal keymaps (formerly in lua/user/keymaps.lua) can be added here using `map`.
