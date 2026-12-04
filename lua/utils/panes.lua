-- Pane helpers. A pane is a Neovim window; a buffer is what a pane shows.
-- Shared by the <C-w> close ladder and the encoder scroll/resize layers.

local M = {}

-- Non-floating windows in the current tabpage. Floats are not panes: this
-- matches :close's own last_window() check (window.c one_window()).
function M.pane_count()
  local n = 0
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(win).relative == '' then
      n = n + 1
    end
  end
  return n
end

function M.is_last_pane()
  return M.pane_count() == 1
end

function M.is_last_tab()
  return #vim.api.nvim_list_tabpages() == 1
end

-- Leave Insert/Replace/Terminal-input or Visual/Select so whatever runs next
-- lands in Normal mode. :close alone leaves Select mode active in the surviving
-- pane, and `:normal! <Esc>` inside a mapping callback does not stick.
function M.to_normal_mode()
  local m = vim.api.nvim_get_mode().mode
  if m:find '^[vVsS]' then
    vim.fn.feedkeys('\27', 'x')
  elseif m:find '^[iRrt]' then
    vim.cmd.stopinsert()
  end
end

-- ── Close ladder actions ────────────────────────────────────────────────────
-- "close" = the pane goes away, its buffer stays (hidden under 'hidden',
-- unloaded otherwise, exactly like builtin :close). "wipe" = the buffer goes
-- too (a terminal job is killed).

-- Close the current pane. As the last pane of the last tab, builtin :close
-- fails with E444; blank the pane with :enew instead so Neovim stays open.
function M.close()
  if M.is_last_pane() and M.is_last_tab() then
    vim.cmd.enew()
  else
    vim.cmd.close()
  end
end

-- Close the current pane and destroy its buffer.
function M.wipe()
  local buf = vim.api.nvim_get_current_buf()
  pcall(M.close) -- E37 on a modified buffer only skips the close; the wipe is the point
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_delete(buf, { force = true })
  end
end

-- Close every other pane in the tab; their buffers stay.
function M.only()
  vim.cmd.only()
end

-- :only, then wipe every buffer those panes showed that is no longer displayed.
function M.wipe_others()
  local cur = vim.api.nvim_get_current_win()
  local shown = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if win ~= cur then
      shown[vim.api.nvim_win_get_buf(win)] = true
    end
  end
  vim.cmd.only()
  for buf in pairs(shown) do
    if vim.api.nvim_buf_is_valid(buf) and #vim.fn.win_findbuf(buf) == 0 then
      vim.api.nvim_buf_delete(buf, { force = true })
    end
  end
end

-- Close the current tab page, panes and all; buffers stay. E784 on the last tab.
function M.close_tab()
  vim.cmd.tabclose()
end

-- ── Resize helpers ──────────────────────────────────────────────────────────

-- A window with no vertical neighbors has nowhere to donate height: `:resize -2`
-- would strand dead rows above the command-line. Guard height shrinks against
-- that; height growth and all width resizes stay unguarded.
function M.has_vertical_neighbor()
  local cur = vim.fn.winnr()
  return vim.fn.winnr 'j' ~= cur or vim.fn.winnr 'k' ~= cur
end

function M.resize_vertical(amount)
  if amount < 0 and not M.has_vertical_neighbor() then
    return
  end
  vim.cmd('resize ' .. (amount > 0 and '+' or '') .. amount)
end

-- Encoder resize: move the divider to the right of the current pane by `step`
-- in the tick direction (a left tick narrows, a right tick widens). A rightmost
-- pane has no divider on its right, so it moves its left one instead (a left
-- tick widens). Same for the divider below, through the guarded resize_vertical.
function M.smart_resize_horizontal(direction, step)
  local rightmost = vim.fn.winnr() == vim.fn.winnr 'l'
  local delta = (direction > 0) ~= rightmost and step or -step
  vim.cmd('vertical resize ' .. (delta > 0 and '+' or '') .. delta)
end

function M.smart_resize_vertical(direction, step)
  local bottommost = vim.fn.winnr() == vim.fn.winnr 'j'
  local delta = (direction > 0) ~= bottommost and step or -step
  M.resize_vertical(delta)
end

return M
