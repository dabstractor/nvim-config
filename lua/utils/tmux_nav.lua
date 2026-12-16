-- Unified nvim/tmux window navigation for the <C-w>h/j/k/l chords.
-- Inside nvim: plain wincmd. At a border, hand off to tmux: select-pane moves
-- to the adjacent pane and — exactly like tmux panes — wraps around to the
-- pane on the opposite side of the screen when the pane is at the edge.
-- Zoom is preserved (select-pane -Z). Outside tmux ($TMUX unset) this is the
-- native <C-w>h/j/k/l. tmux side: in nvim panes the C-Space leader only sends
-- C-w (tmux.conf root binding), so C-Space+h/j/k/l mirrors prefix+h/j/k/l.
-- Verified end-to-end in /tmp/nvimlab (harness.py).
local M = {}
M.dirs = { h = '-L', j = '-D', k = '-U', l = '-R' }
local function tmux_socket()
  local t = vim.env.TMUX
  if not t or t == '' then return nil end
  return t:match('^[^,]+')
end
-- True only when THIS nvim owns the terminal of the tmux pane named by
-- $TMUX_PANE. $TMUX alone is not enough: a GUI started from a shell inside
-- tmux (Neovide) inherits $TMUX/$TMUX_PANE without owning the pane's tty.
-- Requires a real terminal and that it is the pane's #{pane_tty}. Cached.
-- Nvim has no ttyname(): find the terminal nvim owns via /proc (Linux).
local function own_tty()
  for _, fd in ipairs({ 0, 1, 2 }) do
    local ok, path = pcall(vim.uv.fs_readlink, '/proc/self/fd/' .. fd)
    if ok and type(path) == 'string' and (path:match('^/dev/pts/%d+$') or path:match('^/dev/tty%d+$') or path == '/dev/console') then
      return path
    end
  end
  return ''
end

local cached_in_tmux
function M.in_tmux()
  if cached_in_tmux ~= nil then
    return cached_in_tmux
  end
  cached_in_tmux = false
  local sock, pane = tmux_socket(), vim.env.TMUX_PANE or ''
  local tty = own_tty()
  if sock and pane ~= '' and tty ~= '' then
    local pane_tty = vim.trim(vim.fn.system({ 'tmux', '-S', sock, 'display-message', '-p', '-t', pane, '#{pane_tty}' }))
    cached_in_tmux = vim.v.shell_error == 0 and pane_tty == tty
  end
  return cached_in_tmux
end

function M.navigate(dir)
  local win = vim.api.nvim_get_current_win()
  vim.cmd('wincmd ' .. dir) -- h/j/k/l never wrap inside nvim: a no-op at the border
  if vim.api.nvim_get_current_win() ~= win then return end
  if not M.in_tmux() then return end
  local pane = vim.env.TMUX_PANE
  vim.fn.system({ 'tmux', '-S', tmux_socket(), 'select-pane', '-t', pane, '-Z', M.dirs[dir] })
end
-- Leader double/triple taps are detected in tmux (see tmux.conf root binding):
-- nvim cannot measure press timing because keys queue while it is busy. tmux
-- needs one thing from nvim: "the leader chord has been completed" -- any key
-- after the leader -- so a later leader press is a fresh press, not a "slow
-- double". Reported asynchronously by clearing the pane's @leader_seen.
if M.in_tmux() then
  local leader = vim.fn.keytrans(vim.api.nvim_replace_termcodes('<C-w>', true, true, true)) -- '<C-W>'
  local pending = false
  vim.on_key(function(_, typed)
    local t = vim.fn.keytrans(typed)
    if t == leader then
      pending = true
    elseif t:sub(1, #leader) == leader or pending then
      pending = false
      vim.fn.jobstart({ 'tmux', '-S', tmux_socket(), 'set-option', '-p', '-t', vim.env.TMUX_PANE, '@leader_seen', '0' }, { detach = true })
    end
  end)
end

return M
