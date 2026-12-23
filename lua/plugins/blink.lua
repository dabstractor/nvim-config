-- Run a minuet virtual-text action when a suggestion is on show. The action returns
-- nothing, so report whether anything was visible (false continues the blink keymap chain).
local function minuet_vt(action)
  return function()
    local vt = require('minuet.virtualtext')
    if not vt.action.is_visible() then
      return false
    end
    vt.action[action]()
    return true
  end
end

return {
  -- blink.cmp: fast (Rust-backed) completion. Replaces nvim-cmp + its source
  -- constellation. Loads at startup so lsp.lua can pull LSP capabilities from it.
  'Saghen/blink.cmp',
  version = '*',
  event = 'InsertEnter',
  dependencies = {
    {
      'L3MON4D3/LuaSnip',
      version = 'v2.*',
      build = 'make install_jsregexp',
      config = function()
        require('luasnip.loaders.from_snipmate').lazy_load()
        require('luasnip.loaders.from_vscode').lazy_load()
      end,
      dependencies = 'rafamadriz/friendly-snippets',
    },
    { 'Saghen/blink.compat', version = '*', lazy = true, opts = {} },
  },
  opts = {
    snippets = { preset = 'luasnip' },
    -- Use the pure-Lua fuzzy matcher. codesnap.nvim's bundled .so pollutes
    -- package.cpath and would otherwise hijack require('blink_cmp_fuzzy').
    fuzzy = { implementation = 'lua' },
    -- Keymaps mirror the old nvim-cmp behaviour:
    --   CR / C-l  -> accept (else fallback)
    --   Tab       -> minuet virtual text accept, else snippet expand/jump, else accept, else fallback
    --   S-Tab     -> minuet virtual text next line, else snippet jump back, else fallback
    --   C-j / C-k (+ scrollwheel) -> next / prev
    --   Esc       -> hide menu (else fallback)
    keymap = {
      preset = 'none',
      ['<CR>'] = { 'accept', 'fallback' },
      ['<C-l>'] = { 'accept', 'fallback' },
      -- minuet's suggestions: accept the whole thing (<Tab>) or its next line (<S-Tab>)
      -- when one is shown, else continue the chain.
      ['<Tab>'] = { minuet_vt('accept'), 'snippet_forward', 'accept', 'fallback' },
      ['<S-Tab>'] = { minuet_vt('accept_line'), 'snippet_backward', 'fallback' },
      ['<C-j>'] = { 'select_next', 'fallback' },
      ['<C-k>'] = { 'select_prev', 'fallback' },
      ['<ScrollWheelDown>'] = { 'select_next', 'fallback' },
      ['<ScrollWheelUp>'] = { 'select_prev', 'fallback' },
      ['<C-Space>'] = { 'show', 'show_documentation', 'hide_documentation' },
      -- NOTE: <Esc> is intentionally NOT mapped here. blink's 'hide' action would
      -- swallow Esc (preventing insert-mode exit). Letting it fall through to the
      -- default (and concessions.lua) keeps `Esc` -> exit insert working.
    },
    appearance = { nerd_font_variant = 'mono' },
    sources = {
      default = { 'lsp', 'path', 'snippets', 'buffer' },
      per_filetype = { sql = { 'vim-dadbod-completion', 'buffer', 'lsp' } },
      providers = {
        ['vim-dadbod-completion'] = { module = 'blink.compat.source', name = 'vim-dadbod-completion' },
      },
    },
    completion = {
      documentation = { auto_show = true, auto_show_delay_ms = 200 },
      -- blink's own ghost text is off: minuet's virtual text is the inline suggestion
      -- (it shows even while this menu is open, and the two would overlap).
      ghost_text = { enabled = false },
    },
    signature = { enabled = true },
  },
}
