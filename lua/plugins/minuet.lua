-- Inline AI completion on the local Qwen4 (Strata). minuet's default prompt is tuned for
-- frontier chat models and made the local model run away (echoing file context, adding
-- whole new keybinds). The prompt below is written for it: the after-cursor text already
-- exists, the blocks join mid-line, size the completion to the situation, two short few-shots.
-- Frontend: minuet's own virtual text (multi-line ghost lines, incremental accept).
-- <Tab> (whole) / <S-Tab> (next line) are routed through blink.lua; Alt keys are minuet's own.
return {
  'milanglacier/minuet-ai.nvim',
  dependencies = { 'nvim-lua/plenary.nvim' },
  config = function()
    local system = {
      template = [[You are a code completion engine. You receive two blocks that are JOINED AT THE CURSOR:
- CODE BEFORE CURSOR: the text immediately before the cursor (the cursor is at its very end)
- CODE AFTER CURSOR: the text that ALREADY EXISTS in the file immediately after the cursor

Output ONLY the text to insert at the cursor. Nothing else.

Rules:
1. Raw source text only: no explanation, no markdown, no code fences, no backticks.
2. Never copy or repeat text from either block. The after-cursor text already exists; your output must end exactly where it begins.
3. Match the file's style, naming and indentation; follow the nearby examples in the file.
4. Size the completion to the situation: inside a string value, argument or identifier, complete just that value/word/line; at a statement boundary, complete the next statement or block only when it clearly follows from the code before the cursor.
5. Do not start with a newline unless the cursor is at the end of a complete line.
6. End your output with <endCompletion>.]],
    }
    local chat_input = {
      template = '{{{language}}}\n{{{tab}}}\nCODE BEFORE CURSOR:\n{{{context_before_cursor}}}\nCODE AFTER CURSOR:\n{{{context_after_cursor}}}',
    }
    local few_shots = {
      { role = 'user', content = '# language: python\nCODE BEFORE CURSOR:\ndef fib(n):\n    if n < 2:\n        return n\n    return fib(n - 1) + fib(n - \nCODE AFTER CURSOR:\n\nprint(fib(10))' },
      { role = 'assistant', content = '2)\n<endCompletion>' },
      { role = 'user', content = '# language: javascript\nCODE BEFORE CURSOR:\nconst config = {\n    host: "localhost",\n    port: 8080,\n    retries: 3,\n    timeoutMs: \nCODE AFTER CURSOR:\n};\nexport default config;' },
      { role = 'assistant', content = '5000,\n<endCompletion>' },
    }

    -- nemochonk narrates under the gap-fill prompt unless told not to; give it a stricter rule
    local system_strict = vim.tbl_extend('force', {}, system)
    system_strict.template = 'Do not describe what you are doing or why. Your very first token must be the first character of the inserted text.\n' .. system.template

    require('minuet').setup {
      provider = 'openai_compatible',
      request_timeout = 15, -- Strata serves one request at a time; wait our turn in its FIFO
      context_window = 8000, -- ~2k tokens keeps prompt eval around a second on this model
      provider_options = {
        openai_compatible = {
          model = 'qwen4-35b-a3b-ud-iq4_xs',
          name = 'AI',
          end_point = 'http://192.168.1.221:31490/v1/chat/completions',
          api_key = function() return 'strata-local' end,
          stream = true,
          system = system,
          chat_input = chat_input,
          few_shots = few_shots,
          optional = {
            max_tokens = 128,
            temperature = 0.0,
            stop = { '<endCompletion>' },
            chat_template_kwargs = { enable_thinking = false }, -- Qwen4 is a reasoning model
          },
        },
        openai = { -- second endpoint: nemochonk-ultra on the merika host (also Strata, chat completions)
          model = 'nemochonk-ultra',
          api_key = function() return 'strata-local' end,
          end_point = 'http://192.168.1.232:31490/v1/chat/completions',
          stream = true,
          system = system_strict,
          chat_input = chat_input,
          few_shots = few_shots,
          optional = {
            max_tokens = 128,
            temperature = 0.0,
            stop = { '<endCompletion>' },
            chat_template_kwargs = { enable_thinking = false },
          },
        },
      },
      virtualtext = {
        auto_trigger_ft = { '*' },
        -- blink's LSP menu is open most of the time while typing; the default (false) hides
        -- minuet's ghost text whenever the menu is visible, i.e. almost always.
        show_on_completion_menu = true,
        keymap = {
          accept_word = '<A-w>',
          next = '<A-]>', -- cycle to the next suggestion, or request one manually
          prev = '<A-[>',
          dismiss = '<A-e>',
        },
      },
    }

    -- Cycle the completion backend: Strata qwen4 <-> merika nemochonk.
    local cycle = { 'openai_compatible', 'openai' }
    local labels = { openai_compatible = 'qwen4-35b (strata .221)', openai = 'nemochonk-ultra (merika .232)' }
    vim.keymap.set('n', '<leader>mm', function()
      local cur = vim.iter(cycle):enumerate():find(function(_, v) return v == require('minuet').config.provider end)
      local next = cycle[(cur[1] % #cycle) + 1]
      require('minuet').change_provider(next)
      vim.notify('minuet: ' .. labels[next])
    end, { desc = 'minuet: cycle LLM provider' })
  end,
}
