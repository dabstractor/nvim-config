-- Run from the config root: nvim --headless -u NONE -i NONE -l tests/pane_resize.lua
vim.opt.rtp:prepend(vim.uv.cwd())

-- Advance elapsed time without pumping Neovim's event loop. A wheel event
-- must see expiry even if a scheduled timer callback hasn't had a chance to run.
local now_ms = 10000
local function advance(ms)
  now_ms = now_ms + ms
end
vim.uv.hrtime = function()
  return now_ms * 1000000
end
require 'keymaps'

local function send(keys)
  vim.api.nvim_feedkeys(vim.keycode(keys), 'mx', false)
end
local function height()
  return vim.api.nvim_win_get_height(0)
end
local function line()
  return vim.api.nvim_win_get_cursor(0)[1]
end

local window_leader = vim.g.window_leader

vim.o.lines = 50
vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.tbl_map(tostring, vim.fn.range(1, 100)))
vim.cmd.split()
vim.cmd.wincmd 'k'
vim.api.nvim_win_set_cursor(0, { 30, 0 })
vim.opt_local.scroll = 3

local start_height = height()
send((window_leader .. '<ScrollWheelDown>'))
assert(height() == start_height + 2 and line() == 30, 'prefixed wheel must resize')
advance(1499)
send '<ScrollWheelDown>'
assert(height() == start_height + 4 and line() == 30, 'wheel just before expiry must resize')
advance(1499)
send '<Down>'
assert(height() == start_height + 6 and line() == 30, 'wheel repeat must renew the deadline for arrows too')
advance(1500)
local scroll = vim.opt_local.scroll:get()
send '<ScrollWheelDown>'
assert(height() == start_height + 6 and line() == 30 + scroll, 'first wheel at expiry must scroll, not resize')
send '2<Down>'
assert(height() == start_height + 6 and line() == 32 + scroll, 'expired arrows must keep normal counts and motion')

vim.fn.setreg('/', '32')
vim.v.hlsearch = 1
send((window_leader .. '<Up>'))
assert(height() == start_height + 4, 'prefixed arrow must start a new sequence')
send '<Esc>'
assert(vim.v.hlsearch == 1, 'first Esc during resize must just cancel resize')
local before = line()
send '<ScrollWheelUp>'
assert(height() == start_height + 4 and line() < before, 'first wheel after Esc must scroll')
send '<Esc>'
assert(vim.v.hlsearch == 0, 'Esc outside resize must clear search highlighting')

vim.v.hlsearch = 1
send((window_leader .. '<ScrollWheelUp>'))
advance(1500)
send '<Esc>'
assert(vim.v.hlsearch == 0, 'first Esc after reaching the deadline must clear search highlighting')

-- A failed vertical resize should scroll immediately and leave repeat off.
send((window_leader .. '<ScrollWheelDown>'))
vim.cmd.only()
-- vim.opt_local.scroll = 3
vim.api.nvim_win_set_cursor(0, { 30, 0 })
local single_height = height()
send '<ScrollWheelDown>'
assert(height() == single_height and line() == 33, 'wheel must scroll if an active resize loses its vertical neighbor')
send '<ScrollWheelDown>'
assert(height() == single_height and line() == 36, 'failed repeat must release the wheel immediately')
send((window_leader .. '<ScrollWheelUp>'))
assert(height() == single_height and line() == 33, 'impossible prefixed growth must scroll instead')
send((window_leader .. '<ScrollWheelDown>'))
assert(height() == single_height and line() == 36, 'impossible prefixed shrink must scroll instead')
send((window_leader .. '<Down>'))
assert(height() == single_height and line() == 37, 'impossible prefixed arrow must do its normal motion')

vim.cmd.vsplit()
vim.cmd.wincmd 'h'
vim.opt_local.scroll = 3
local side_height, side_line = height(), line()
send((window_leader .. '<ScrollWheelDown>'))
assert(height() == side_height and line() == side_line + 3, 'a side-by-side split is not a vertical resize neighbor')
vim.api.nvim_set_current_line(string.rep('x', 100))
vim.api.nvim_win_set_cursor(0, { line(), 0 })
vim.opt_local.sidescroll = 3
local width = vim.api.nvim_win_get_width(0)
send((window_leader .. '<ScrollWheelRight>'))
assert(vim.api.nvim_win_get_width(0) == width + 2, 'prefixed horizontal wheel must resize')
advance(1500)
send '<ScrollWheelRight>'
assert(vim.api.nvim_win_get_width(0) == width + 2, 'expired horizontal wheel must not resize')
assert(vim.api.nvim_win_get_cursor(0)[2] == 3, 'expired horizontal wheel must move normally')

print 'pane resize: PASS'
