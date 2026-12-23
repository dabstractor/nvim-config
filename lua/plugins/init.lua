return {
  -- (codeium.vim removed in Phase 4: replaced by minuet-ai.nvim on z.ai; see lua/plugins/minuet.lua)

  {
    'mg979/vim-visual-multi',
    branch = 'master',
    lazy = false,
  },

  {
    'cursortab/cursortab.nvim',
    -- version = "*", -- latest tagged release
    lazy = false,
    build = 'cd server && go build',
    config = function()
      -- Strata's key (apiKey of "strata-ghost" in ~/.pi/agent/models.json). The
      -- server reads it from vim.env when it starts; export STRATA_API_KEY to override.
      vim.env.STRATA_API_KEY = vim.env.STRATA_API_KEY or 'strata-local'

      require('cursortab').setup {
        provider = {
          -- Qwen4-35B-A3B on Strata (192.168.1.221). Requests go to
          -- url .. completion_path, i.e. /v1/completions.
          type = 'fim', -- fill-in-the-middle, for Qwen models
          url = 'http://192.168.1.221:31490',
          model = 'qwen4-35b-a3b-ud-iq4_xs',
          -- api_key_env = '',
          -- Qwen FIM tokens; repo_name + file_sep add cross-file context.
          fim_tokens = {
            prefix = '<|fim_prefix|>',
            suffix = '<|fim_suffix|>',
            middle = '<|fim_middle|>',
            repo_name = '<|repo_name|>',
            file_sep = '<|file_sep|>',
          },
          -- The server is shared (Pi uses this model too), so requests can queue.
          completion_timeout = 10000,
        },
        -- <Tab> accepts the shown completion or jumps to the shown cursor target,
        -- <S-Tab> takes the next word or line. In insert mode those keys belong to
        -- blink.cmp, which tries cursortab first (see blink.lua). Completions on
        -- their own in insert mode only: normal-mode <Tab>/<S-Tab> switch buffers.
        behavior = { enabled_modes = { 'insert' } },
      }
    end,
  },
  {
    'kdheepak/lazygit.nvim',
    cmd = {
      'LazyGit',
      'LazyGitConfig',
      'LazyGitCurrentFile',
      'LazyGitFilter',
      'LazyGitFilterCurrentFile',
    },
    -- optional for floating window border decoration
    dependencies = {
      'nvim-lua/plenary.nvim',
    },
  },

  -- (indent-blankline removed in Phase 2; mini.indentscope provides the guide line.)

  {
    'kylechui/nvim-surround',
    version = '*', -- Use for stability; omit to use `main` branch for the latest features
    event = 'VeryLazy',
    config = function()
      require('nvim-surround').setup()
    end,
  },

  {
    'ibhagwan/fzf-lua',
    -- optional for icon support
    dependencies = { 'nvim-tree/nvim-web-devicons' },
    config = function()
      -- calling `setup` is optional for customization
      require('fzf-lua').setup {}
    end,
  },

  { 'rafcamlet/nvim-luapad', requires = 'antoinemadec/FixCursorHold.nvim' },

  {
    'pmizio/typescript-tools.nvim',
    dependencies = { 'nvim-lua/plenary.nvim', 'neovim/nvim-lspconfig' },
    opts = {
      settings = {
        -- These map directly to tsserver's UserPreferences.
        tsserver_file_preferences = {
          -- Auto-import: accepting a completion for an export from another
          -- module makes tsserver emit the `import` statement via the LSP
          -- additionalTextEdits that blink.cmp applies on accept.
          includePackageJsonAutoImports = 'on',
          includeCompletionsForModuleExports = true,
          includeCompletionsForImportStatements = true,
          -- Inlay hints (the display layer is toggled by vim.lsp.inlay_hint
          -- in lua/lsp.lua; tsserver must be asked to *produce* them here).
          includeInlayParameterNameHints = 'all',
          includeInlayParameterNameHintsWhenArgumentMatchesName = false,
          includeInlayFunctionLikeReturnTypeHints = true,
          includeInlayFunctionDeclarationTypeHints = true,
          -- includeInlayPropertyDeclarationTypeHints = true,
          -- includeInlayVariableTypeHints = true,
          -- includeInlayEnumMemberValueHints = true,
        },
      },
    },
  },

  {
    'folke/trouble.nvim',
    dependencies = { 'nvim-tree/nvim-web-devicons' },
    config = function()
      require('trouble').setup {
        -- your configuration comes here
        -- or leave it empty to use the default settings
        -- refer to the configuration section below
      }
    end,
  },

  'folke/flash.nvim',

  'folke/flash.nvim',

  'folke/zen-mode.nvim',

  'folke/twilight.nvim',

  'folke/snacks.nvim',

  'rafcamlet/nvim-luapad',

  'Mohammed-Taher/AdvancedNewFile.nvim',

  'mfussenegger/nvim-lua-debugger',

  'h3pei/copy-file-path.nvim',

  'tpope/vim-fugitive',

  'Rykka/lastbuf.vim',

  'vim-scripts/Rename2',

  'nvim-pack/nvim-spectre',

  'onsails/lspkind.nvim',

  'ThePrimeagen/refactoring.nvim',

  'JoseConseco/telescope_sessions_picker.nvim',

  'xiyaowong/nvim-transparent',

  'mbbill/undotree',

  'fabridamicelli/cronex.nvim',

  'smoka7/hop.nvim',

  'nvim-telescope/telescope-symbols.nvim',

  'ton/vim-bufsurf',

  'subnut/nvim-ghost.nvim',
}
