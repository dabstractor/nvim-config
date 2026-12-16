-- Rotary-encoder / wheel scroll and pane-resize layers (window leader + ticks).
--
-- A "tick" is one wheel event or arrow key. What a tick does is decided in
-- order:
--   1. a resize is active (any tick within `resize.tail_ms` of the last
--      resize keeps resizing)                                -> resize
--   2. window leader + tick                                  -> resize (starts 1)
--   3. the modifiers on the tick                             -> a scroll layer
-- Both input paths are bound because terminals differ: a real wheel arrives
-- as <ScrollWheel*>, while Alacritty's [mouse] bindings and tmux (mouse off)
-- hand ticks over as arrow keys (<S-Up>, <C-Up>, <C-S-Up>).
--
-- Mirror of tmux.conf: bare = scroll, S- = half page, C- = paragraph ({ / }),
-- C-S- = mega, prefix+tick = resize with a trailing timeout.
--
-- Scroll layers are expr mappings that return keys, so Neovim runs them in the
-- current mode after evaluation: in Insert/Replace they get a single <C-o>
-- prefix (one normal command, no new undo chunk), in Visual they extend the
-- selection. Nested feedkeys() from a callback is avoided on purpose: with 'x'
-- it ends Insert mode.

local M = {}
-- print(vim.opt.scroll:get())
local scroll = vim.opt.scroll:get()
print(scroll)

M.spec = {
  -- Scroll layers, keyed by the modifier prefix of Neovim key notation.
  -- The first entry is the bare tick. `pages` is a fraction of the current
  -- pane's height/width (tmux uses pane_height the same way).
  layers = {
    { mods = '', lines = 1, cols = 1, desc = '1 line' }, -- encoders emit ~100 events per detent
    { mods = 'S-', pages = 0.5, desc = 'half page' },
    { mods = 'C-', paragraph = true, desc = 'paragraph' }, -- { / }; sideways: WORDs (B / W)
    { mods = 'C-S-', pages = 3, desc = 'mega' },
  },
  resize = {
    tail_ms = 800, -- bare ticks keep resizing this long after the last resize
    step = {
      mode = 'clamp', -- 'fixed' | 'pct' | 'clamp'
      fixed = { rows = 2, cols = 2 },
      pct = { rows = 0.05, cols = 0.03 }, -- share of the screen (vim.o.lines / vim.o.columns)
      clamp = { rows = { pct = 0.05, min = 2, max = 5 }, cols = { pct = 0.05, min = 2, max = 4 } },
    },
  },
}

local panes = require 'utils.panes'

local tc = function(keys)
  return vim.api.nvim_replace_termcodes(keys, true, false, true)
end

local resize_until = 0

function M.active()
  return vim.uv.hrtime() < resize_until
end

function M.cancel()
  resize_until = 0
end

-- Resize step for an axis ('v' = rows, 'h' = cols) per spec.resize.step.
function M.step_for(axis)
  local s = M.spec.resize.step
  local key = axis == 'v' and 'rows' or 'cols'
  if s.mode == 'fixed' then
    return math.max(1, s.fixed[key])
  end
  local pct = s.mode == 'pct' and s.pct[key] or s.clamp[key].pct
  local screen = axis == 'v' and vim.o.lines or vim.o.columns
  local n = math.floor(screen * pct + 0.5)
  if s.mode == 'clamp' then
    n = math.max(s.clamp[key].min, math.min(s.clamp[key].max, n))
  end
  return math.max(1, n)
end

-- Normal-mode keys for a layer on an axis ('v' rows, 'h' cols) in a direction
-- (-1 = up/left, +1 = down/right).
function M.layer_keys(layer, axis, dir)
  if layer.paragraph then
    return axis == 'v' and (dir < 0 and '{' or '}') or (dir < 0 and 'B' or 'W')
  end
  local count
  if layer.pages then
    local extent = axis == 'v' and vim.api.nvim_win_get_height(0) or vim.api.nvim_win_get_width(0)
    count = math.max(1, math.floor(extent * layer.pages))
  else
    count = axis == 'v' and layer.lines or layer.cols
  end
  local motion = axis == 'v' and scroll .. (dir < 0 and 'k' or 'j') or vim.opt.sidescroll:get() .. (dir < 0 and 'h' or 'l')
  return count .. motion
end

-- Bare wheel: scroll the viewport (not the cursor) by the bare layer's unit.
local function wheel_keys(axis, dir)
  local bare = M.spec.layers[1]
  local n = axis == 'v' and bare.lines or bare.cols
  -- return n .. (axis == 'v' and (dir < 0 and '<C-y>' or '<C-e>') or (dir < 0 and 'zh' or 'zl'))
  return (axis == 'v' and '2' .. (dir < 0 and 'k' or 'j') or (dir < 0 and 'h' or 'l'))
  -- return
end

local function for_mode(keys)
  if vim.api.nvim_get_mode().mode:find '^[iR]' then
    return tc '<C-o>' .. tc(keys)
  end
  return tc(keys)
end

local DIRECTIONS = {
  { 'Up', 'v', -1 },
  { 'Down', 'v', 1 },
  { 'Left', 'h', -1 },
  { 'Right', 'h', 1 },
}

---@param leader string|nil window leader, e.g. vim.g.window_leader
function M.setup(leader)
  for _, d in ipairs(DIRECTIONS) do
    local name, axis, dir = d[1], d[2], d[3]
    local arrow, wheel = '<' .. name .. '>', '<ScrollWheel' .. name .. '>'
    local plug = '<Plug>(PaneResize' .. name .. ')'

    local function can_resize()
      -- Nothing above/below: a vertical tick has nothing to resize. Cancel the
      -- repeat and let this very input act as a plain scroll/arrow instead.
      if axis == 'v' and not panes.has_vertical_neighbor() then
        M.cancel()
        return false
      end
      return true
    end

    local function resize()
      local step = M.step_for(axis) * math.max(1, vim.v.count)
      local smart = axis == 'v' and panes.smart_resize_vertical or panes.smart_resize_horizontal
      smart(dir, step)
      resize_until = vim.uv.hrtime() + M.spec.resize.tail_ms * 1e6
    end

    vim.keymap.set({ 'n', 'i' }, plug, resize, { desc = 'Resize pane ' .. name:lower() })

    -- 1. bare tick: resize while a resize is active, otherwise native
    vim.keymap.set({ 'n', 'i' }, arrow, function()
      return M.active() and can_resize() and plug or arrow
    end, { expr = true, silent = true, desc = 'Resize pane ' .. name:lower() .. ' (while resizing)' })
    vim.keymap.set({ 'n', 'v', 'i' }, wheel, function()
      if M.active() and can_resize() then
        resize()
        return ''
      end
      return for_mode(wheel_keys(axis, dir))
    end, { expr = true, silent = true, desc = 'Scroll ' .. name:lower() })

    if leader then
      -- 2. leader + tick starts a resize
      vim.keymap.set({ 'n', 'i' }, leader .. arrow, function()
        return can_resize() and plug or arrow
      end, { expr = true, silent = true, desc = 'Resize pane ' .. name:lower() })
      vim.keymap.set({ 'n', 'i' }, leader .. wheel, function()
        if can_resize() then
          resize()
          return ''
        end
        return for_mode(wheel_keys(axis, dir))
      end, { expr = true, silent = true, desc = 'Resize pane ' .. name:lower() })
    end

    -- 3. modifier layers, on both wheel events and arrow keys
    for i = 2, #M.spec.layers do
      local layer = M.spec.layers[i]
      local desc = 'Scroll ' .. name:lower() .. ' (' .. layer.desc .. ')'
      for _, key in ipairs { '<' .. layer.mods .. name .. '>', '<' .. layer.mods .. 'ScrollWheel' .. name .. '>' } do
        vim.keymap.set({ 'n', 'v', 'i' }, key, function()
          return for_mode(M.layer_keys(layer, axis, dir))
        end, { expr = true, silent = true, desc = desc })
      end
    end
  end
  return M
end

return M
