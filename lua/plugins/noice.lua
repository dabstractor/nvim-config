return {
  'folke/noice.nvim',
  config = function(_, opts)
    if not vim.g.neovide then
      require('noice').setup(opts)
      return
    end

    local timer = vim.uv.new_timer()

    if not timer then
      return
    end

    timer:start(
      0,
      20,
      vim.schedule_wrap(function()
        for _, ui in ipairs(vim.api.nvim_list_uis()) do
          if ui.ext_cmdline or ui.ext_messages then
            return
          end
        end

        if not timer then
          return
        end

        timer:close()
        timer = nil -- later queued callbacks stop at the guard above

        require('noice').setup {
          cmdline = { enabled = true },
          messages = {
            enabled = true,
            view_search = 'virtualtext', -- Keeps search count clean alongside statusline
          },
          routes = {
            -- Route macro recording to statusline instead of a popup notification
            {
              filter = { event = 'msg_showmode' },
              view = 'mini', -- Or skip if solely relying on statusline.mode
            },
          },
        }
      end)
    )
  end,
}
