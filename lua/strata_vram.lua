-- Reserve VRAM for the desktop while a neovide window is open, through ~/.local/bin/strata-vram.
-- Does nothing unless Strata is reachable and its model is loaded.

local M = {}

M.defaults = {
  exe = 'strata-vram',
  lease = vim.g.strata_vram_lease or '2048m', -- kept free on top of Strata's launch default
  name = 'neovide', -- one shared lease: more windows replace it instead of stacking
  ttl = '20m', -- expires this long after the last renewal, so a killed window cannot leak it
  renew_ms = 10 * 60 * 1000,
  check_ms = 5000, -- Strata must answer its status call within this
  attempts = 3, -- status checks, spaced out, before giving up for this session
  retry_ms = 20000,
  lease_ms = 30000, -- reserving can make the engine resize, which is slower than a status call
}

local timer

-- Runs the CLI without blocking the UI; cb(ok, output) exactly once, by timeout at the latest.
local function run(opts, args, timeout_ms, cb)
  local out, killer, done = {}, nil, false
  local function finish(code)
    if done then
      return
    end
    done = true
    if killer then
      killer:stop()
      killer:close()
    end
    cb(code == 0, table.concat(out, '\n'))
  end
  local job = vim.fn.jobstart(vim.list_extend({ opts.exe }, args), {
    on_stdout = function(_, lines)
      vim.list_extend(out, lines)
    end,
    on_stderr = function(_, lines)
      vim.list_extend(out, lines)
    end,
    on_exit = function(_, code)
      vim.schedule(function()
        finish(code)
      end)
    end,
  })
  if job <= 0 then
    done = true
    cb(false, '')
    return
  end
  killer = vim.uv.new_timer()
  killer:start(timeout_ms, 0, function()
    vim.schedule(function()
      pcall(vim.fn.jobstop, job)
    end)
  end)
end

local function lease(opts)
  run(opts, { opts.lease, '--name', opts.name, '--for', opts.ttl }, opts.lease_ms, function(ok, out)
    if not ok then
      if timer then
        timer:stop()
        timer:close()
        timer = nil
      end
      vim.notify('strata-vram: could not reserve VRAM: ' .. out:sub(1, 200), vim.log.levels.WARN)
      return
    end
    if not timer then
      timer = vim.uv.new_timer()
      timer:start(opts.renew_ms, opts.renew_ms, function()
        vim.schedule(function()
          lease(opts)
        end)
      end)
    end
  end)
end

local function check(opts, attempt)
  run(opts, { 'status' }, opts.check_ms, function(ok, out)
    if ok and out:match('%(%S+, loaded,') then
      lease(opts)
    elseif attempt < opts.attempts then
      vim.defer_fn(function()
        check(opts, attempt + 1)
      end, opts.retry_ms)
    end
  end)
end

function M.start(overrides)
  local opts = vim.tbl_extend('force', M.defaults, overrides or {})
  if timer or vim.fn.executable(opts.exe) ~= 1 then
    return
  end
  check(opts, 1)
end

if vim.g.neovide and vim.g.strata_vram ~= false then
  M.start()
end

return M
